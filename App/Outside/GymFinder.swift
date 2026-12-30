import FlexCore
import Foundation
import Observation
import UIKit
import UserNotifications

/// Knows which gym the user is in (S38). Everything is off until they turn it
/// on, and nothing it knows leaves the phone.
@MainActor @Observable
final class GymFinder {
    /// Picks the gym the user walked into.
    private(set) var isOn: Bool
    /// Reminds them to start when they arrive.
    private(set) var reminds: Bool
    /// Nil until iOS reports it, a moment after launch.
    private(set) var access: PlaceAccess?
    /// The gym they are in now, if FLEX knows it.
    private(set) var here: UUID?
    private(set) var places: GymPlaces
    /// The gyms that still exist. An archived one is never picked.
    var gyms: Set<UUID> = [] { didSet { if gyms != oldValue { watch() } } }

    private let source: any PlaceSource
    private let isDemo: Bool
    private var search: Task<Void, Never>?
    /// iOS also reports the access each time FLEX opens. Only an answer to a
    /// question may bring up the next one.
    private var isAsking = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    private static let onKey = "findsGym", remindsKey = "remindsAtGym", lastKey = "lastGymReminder"

    init(isDemo: Bool, places: GymPlaces) {
        self.isDemo = isDemo
        self.places = isDemo ? GymPlaces() : places
        isOn = !isDemo && UserDefaults.standard.bool(forKey: Self.onKey)
        reminds = !isDemo && UserDefaults.standard.bool(forKey: Self.remindsKey)
        source = isDemo ? FakePlaces() : ApplePlaces.shared
        source.onAccess = { [weak self] in self?.accessChanged($0) }
    }

    var usesPlaces: Bool { isOn || reminds }

    /// Why nothing happens although it is on, in words for the user.
    var problem: String? {
        guard usesPlaces else { return nil }
        switch access {
        case .refused: return "Location is off for FLEX. Turn it on in Settings."
        case .rough: return "FLEX needs Precise Location to tell gyms apart. Turn it on in Settings."
        case .whenOpen where reminds: return "To remind you while FLEX is closed, set Location to Always in Settings."
        default: return nil
        }
    }

    func setOn(_ on: Bool) {
        isOn = on
        keep(on, Self.onKey)
        if on { ask() } else { here = nil }
        lookAround()
    }

    func setReminds(_ on: Bool) {
        reminds = on
        keep(on, Self.remindsKey)
        if on {
            ask()
            if !isDemo { Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) } }
        }
        watch()
    }

    // MARK: Stories

    /// Asks iOS for the location while FLEX is open, unless the user has answered before. It turns on nothing else.
    func allow() async {
        guard (access ?? .notAsked) == .notAsked else { return }
        await withCheckedContinuation { next in
            waiting.append(next)
            if waiting.count == 1 { source.ask(always: false) }
        }
    }

    /// Where the workout on this card was. It never brings up Apple's question.
    func place(of card: ShareCard) async -> StoryPlace? {
        if let saved = card.whereabouts(places: places, fix: nil, at: .now) { return saved }
        guard card.isFresh(at: .now), let access, access != .notAsked, access != .refused else { return nil }
        return card.whereabouts(places: places, fix: await source.fix(), at: .now)
    }

    /// Finds the gym again. It costs one location, and only when a gym has a place.
    func lookAround() {
        guard isOn, !places.places.isEmpty, search == nil else { return }
        search = Task { [weak self, source] in
            let fix = await source.fix()
            guard let self else { return }
            search = nil
            guard isOn, let fix else { return }
            let new = places.gym(at: fix, among: gyms, before: here)
            if new != here { here = new }
        }
    }

    /// Remembers that this gym is where the phone is now.
    func savePlace(of gymId: UUID) async throws {
        guard let fix = await source.fix() else { throw Problem.noFix }
        var changed = places
        guard changed.save(gymId, at: fix) else { throw Problem.roughFix }
        try keep(changed)
        if isOn { here = gymId }
    }

    func removePlace(of gymId: UUID) throws {
        var changed = places
        changed.remove(gymId)
        try keep(changed)
        if here == gymId { here = nil }
    }

    /// Everything goes when the user erases their data.
    func erase() {
        (isOn, reminds, here) = (false, false, nil)
        try? keep(GymPlaces())
    }

    /// At most once a day. The caller has checked that they did not train yet.
    func remind(at gym: String, workout: String?, today: LocalDay) async {
        UserDefaults.standard.set(today.number, forKey: Self.lastKey)
        let content = UNMutableNotificationContent()
        content.title = "You are at \(gym)"
        content.body = workout.map { "\($0) is planned today. Open FLEX to start." } ?? "Open FLEX to start your workout."
        content.sound = .default
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "gym-reminder", content: content, trigger: nil))
    }

    var lastReminder: LocalDay? {
        (UserDefaults.standard.object(forKey: Self.lastKey) as? Int).map(LocalDay.init(number:))
    }

    // MARK: Inside

    /// First while FLEX is open. Apple shows the "Always" question only after that.
    private func ask() {
        if (access ?? .notAsked) == .notAsked {
            isAsking = true
            source.ask(always: false)
        } else if access == .whenOpen, reminds {
            source.ask(always: true)
        }
    }

    private func accessChanged(_ new: PlaceAccess) {
        if access != new { access = new }
        if new != .notAsked {
            let all = waiting
            waiting = []
            for next in all { next.resume() }
        }
        if isAsking, new != .notAsked {
            isAsking = false
            if new == .whenOpen, reminds { source.ask(always: true) }
        }
        watch()
        if new == .whenOpen || new == .always { lookAround() } else { here = nil }
    }

    /// Not before the access is known. When an arrival opens FLEX, dropping the
    /// places and adding them again could lose it.
    private func watch() {
        guard let access else { return }
        source.watch(reminds && access == .always ? places.places.filter { gyms.contains($0.gymId) } : [])
    }

    private func keep(_ value: Bool, _ key: String) {
        if !isDemo { UserDefaults.standard.set(value, forKey: key) }
    }

    private func keep(_ changed: GymPlaces) throws {
        if !isDemo { try PlaceFile.save(changed) }
        places = changed
        watch()
    }

    enum Problem: LocalizedError {
        case noFix, roughFix

        var errorDescription: String? {
            switch self {
            case .noFix: "Your iPhone could not find where you are. Check that Location is on for FLEX, then try again."
            case .roughFix: "Your location is not exact enough here. Try again near a window or outside the door."
            }
        }
    }
}

/// One small file, left out of backups like the heart rates.
enum PlaceFile {
    private static var url: URL { URL.applicationSupportDirectory.appending(path: "GymPlaces.json") }

    static func load() -> GymPlaces {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(GymPlaces.self, from: $0) } ?? GymPlaces()
    }

    static func save(_ places: GymPlaces) throws {
        var file = url
        if places.places.isEmpty {
            if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
            return
        }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(places).write(to: file, options: .atomic)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try file.setResourceValues(values)
    }
}
