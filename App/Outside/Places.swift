import CoreLocation
import FlexCore

/// What the user allows. `rough` means Precise Location is off.
enum PlaceAccess: Equatable { case notAsked, refused, rough, whenOpen, always }

/// Where the phone is, behind a protocol so tests need no real location (S38).
@MainActor
protocol PlaceSource: AnyObject {
    var onAccess: ((PlaceAccess) -> Void)? { get set }
    /// Called with a gym's id when the user walks into it, also when FLEX was closed.
    var onArrival: ((UUID) -> Void)? { get set }
    /// Shows Apple's question, if it can still be asked. The answer comes through `onAccess`.
    func ask(always: Bool)
    /// One fix, or nil when there is none. Nothing keeps running after it.
    func fix() async -> PlaceFix?
    /// Replaces the gyms to wait for. Needs `always`.
    func watch(_ places: [GymPlaces.Place])
}

final class ApplePlaces: NSObject, PlaceSource {
    /// Lives as long as FLEX, because iOS opens FLEX in the background when the user arrives.
    static let shared = ApplePlaces()

    var onAccess: ((PlaceAccess) -> Void)? { didSet { if let access { onAccess?(access) } } }
    var onArrival: ((UUID) -> Void)?
    private let manager = CLLocationManager()
    /// Nil until iOS reports it, a moment after launch.
    private var access: PlaceAccess?
    private var waiting: [CheckedContinuation<PlaceFix?, Never>] = []
    private static let prefix = "gym-"

    private override init() {
        super.init()
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.delegate = self // reports the access soon after
    }

    func ask(always: Bool) {
        if always { manager.requestAlwaysAuthorization() } else { manager.requestWhenInUseAuthorization() }
    }

    func fix() async -> PlaceFix? {
        await withCheckedContinuation { next in
            waiting.append(next)
            if waiting.count == 1 { manager.requestLocation() } // the others get the same answer
        }
    }

    func watch(_ places: [GymPlaces.Place]) {
        // iOS watches at most 20 places for one app.
        let wanted = places.prefix(20).map { place in
            let center = CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
            let region = CLCircularRegion(center: center, radius: GymPlaces.radius, identifier: Self.prefix + place.gymId.uuidString)
            region.notifyOnExit = false
            return region
        }
        let old = manager.monitoredRegions.compactMap { $0 as? CLCircularRegion }.filter { $0.identifier.hasPrefix(Self.prefix) }
        func same(_ a: CLCircularRegion, _ b: CLCircularRegion) -> Bool {
            a.identifier == b.identifier && a.center.latitude == b.center.latitude && a.center.longitude == b.center.longitude
        }
        for region in old where !wanted.contains(where: { same($0, region) }) { manager.stopMonitoring(for: region) }
        for region in wanted where !old.contains(where: { same($0, region) }) { manager.startMonitoring(for: region) }
    }

    private func answer(_ fix: PlaceFix?) {
        let all = waiting
        waiting = []
        for next in all { next.resume(returning: fix) }
    }

    private func setAccess(_ new: PlaceAccess) {
        access = new
        onAccess?(new)
    }
}

/// The manager was made on the main thread, so it also reports there.
extension ApplePlaces: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let isPrecise = manager.accuracyAuthorization == .fullAccuracy
        let new: PlaceAccess = switch manager.authorizationStatus {
        case .notDetermined: .notAsked
        case .authorizedAlways: isPrecise ? .always : .rough
        case .authorizedWhenInUse: isPrecise ? .whenOpen : .rough
        default: .refused
        }
        MainActor.assumeIsolated { setAccess(new) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let fix = locations.last.map { PlaceFix(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude, accuracy: $0.horizontalAccuracy) }
        MainActor.assumeIsolated { answer(fix) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        MainActor.assumeIsolated { answer(nil) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        guard region.identifier.hasPrefix("gym-"), let id = UUID(uuidString: String(region.identifier.dropFirst(4))) else { return }
        MainActor.assumeIsolated { onArrival?(id) }
    }
}

/// Stands at one made-up place, for demo data and tests.
final class FakePlaces: PlaceSource {
    var onAccess: ((PlaceAccess) -> Void)?
    var onArrival: ((UUID) -> Void)?
    func ask(always: Bool) { onAccess?(always ? .always : .whenOpen) }
    func fix() async -> PlaceFix? { PlaceFix(latitude: 40.75, longitude: -73.98, accuracy: 10) }
    func watch(_ places: [GymPlaces.Place]) {}
}
