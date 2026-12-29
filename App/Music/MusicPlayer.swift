import Foundation
import MediaPlayer
import Observation
import UIKit

struct Song: Equatable {
    var title: String
    var artist: String
    var art: UIImage?
}

struct Playlist: Identifiable, Hashable, Sendable {
    let id: UInt64
    let name: String
    let songs: Int
}

/// The Music app (N5). Demo data uses a fake one, so no permission question
/// covers the screen.
@MainActor
protocol MusicPlayer: AnyObject {
    /// Nil until the user was asked.
    var isAllowed: Bool? { get }
    func askPermission() async
    var song: Song? { get }
    var isPlaying: Bool { get }
    func toggle()
    func next()
    func previous()
    func play(_ playlist: UInt64)
    func playlists() async -> [Playlist]
    /// Calls back on every change until its task ends.
    func follow(_ onChange: @escaping @MainActor () -> Void) async
}

/// Controls the Music app itself, so the song goes on when FLEX closes.
@MainActor
final class AppleMusic: MusicPlayer {
    /// Touched only after permission, because iOS would ask at once.
    private var player: MPMusicPlayerController { .systemMusicPlayer }

    var isAllowed: Bool? {
        switch MPMediaLibrary.authorizationStatus() {
        case .authorized: true
        case .notDetermined: nil
        default: false
        }
    }

    func askPermission() async { _ = await Self.ask() }

    /// Outside the main actor, because iOS answers on another thread.
    private nonisolated static func ask() async -> Bool {
        await withCheckedContinuation { answer in
            MPMediaLibrary.requestAuthorization { @Sendable status in answer.resume(returning: status == .authorized) }
        }
    }

    var song: Song? {
        guard isAllowed == true, let item = player.nowPlayingItem else { return nil }
        return Song(title: item.title ?? "Unknown song", artist: item.artist ?? "", art: item.artwork?.image(at: CGSize(width: 320, height: 320)))
    }

    var isPlaying: Bool { isAllowed == true && player.playbackState == .playing }

    func toggle() { if isPlaying { player.pause() } else { player.play() } }

    func next() { player.skipToNextItem() }

    /// Back to the start first, like the Music app.
    func previous() { if player.currentPlaybackTime > 3 { player.skipToBeginning() } else { player.skipToPreviousItem() } }

    func play(_ playlist: UInt64) {
        let query = MPMediaQuery.playlists()
        query.addFilterPredicate(MPMediaPropertyPredicate(value: NSNumber(value: playlist), forProperty: MPMediaPlaylistPropertyPersistentID))
        player.setQueue(with: query)
        player.play()
    }

    func playlists() async -> [Playlist] { isAllowed == true ? await Self.read() : [] }

    @concurrent
    private nonisolated static func read() async -> [Playlist] {
        (MPMediaQuery.playlists().collections ?? []).compactMap { list in
            guard let name = list.value(forProperty: MPMediaPlaylistPropertyName) as? String, list.count > 0 else { return nil }
            return Playlist(id: list.persistentID, name: name, songs: list.count)
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func follow(_ onChange: @escaping @MainActor () -> Void) async {
        guard isAllowed == true else { return }
        let player = player
        player.beginGeneratingPlaybackNotifications()
        defer { player.endGeneratingPlaybackNotifications() }
        async let songs: Void = Self.listen(.MPMusicPlayerControllerNowPlayingItemDidChange, onChange)
        async let states: Void = Self.listen(.MPMusicPlayerControllerPlaybackStateDidChange, onChange)
        _ = await (songs, states)
    }

    private static func listen(_ name: Notification.Name, _ onChange: @MainActor () -> Void) async {
        for await _ in NotificationCenter.default.notifications(named: name).map({ _ in }) { onChange() }
    }
}

@MainActor
final class FakeMusic: MusicPlayer {
    private var place = 0
    private(set) var isPlaying = true
    private let songs = [("Warm Up", "The Demo Band"), ("Heavy Triple", "The Demo Band"), ("Last Set", "Sample Artist")]
    let isAllowed: Bool? = true

    var song: Song? { Song(title: songs[place].0, artist: songs[place].1, art: nil) }

    func askPermission() async {}
    func toggle() { isPlaying.toggle() }
    func next() { place = (place + 1) % songs.count }
    func previous() { place = (place + songs.count - 1) % songs.count }
    func play(_ playlist: UInt64) { (place, isPlaying) = (0, true) }
    func playlists() async -> [Playlist] { [Playlist(id: 1, name: "Leg day", songs: 24), Playlist(id: 2, name: "Long run", songs: 58)] }
    func follow(_ onChange: @escaping @MainActor () -> Void) async {}
}

/// What the Music tab and the running workout show. They always agree.
@MainActor @Observable
final class MusicModel {
    private(set) var isAllowed: Bool?
    private(set) var song: Song?
    private(set) var isPlaying = false
    private(set) var playlists: [Playlist] = []
    @ObservationIgnored private let player: any MusicPlayer

    init(_ player: any MusicPlayer) { self.player = player }

    /// Runs while a screen with music is open.
    func follow() async {
        refresh()
        await player.follow { [weak self] in self?.refresh() }
    }

    func loadPlaylists() async {
        let loaded = await player.playlists()
        if playlists != loaded { playlists = loaded }
    }

    func askPermission() async {
        await player.askPermission()
        refresh()
    }

    func toggle() { run { player.toggle() } }
    func next() { run { player.next() } }
    func previous() { run { player.previous() } }
    func play(_ playlist: Playlist) { run { player.play(playlist.id) } }

    private func run(_ action: () -> Void) {
        action()
        refresh()
    }

    private func refresh() {
        isAllowed = player.isAllowed
        if song != player.song { song = player.song }
        isPlaying = player.isPlaying
    }
}
