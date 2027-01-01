import Foundation

/// The ready-made looks of a shared picture (C12). The user swipes sideways between them.
public enum ShareLook: String, CaseIterable, Identifiable, Sendable {
    case split, volume, place, lifts, sets, muscles, glance, name, plain

    public var id: Self { self }

    public var title: String {
        switch self {
        case .split: "Split"
        case .volume: "Volume"
        case .place: "Location"
        case .lifts: "Top lifts"
        case .sets: "Sets"
        case .muscles: "Muscles"
        case .glance: "At a glance"
        case .name: "Just the name"
        case .plain: "No text"
        }
    }
}

extension ShareCard {
    /// Only the ones with something to show, in the order of the swipe.
    public var looks: [ShareLook] {
        ShareLook.allCases.filter { look in
            switch look {
            case .split: !split.isEmpty
            case .volume: kilograms > 0
            case .place: place != nil || offersPlace
            case .lifts: !lifts.isEmpty
            case .sets: sets > 0
            case .muscles: !muscles.isEmpty
            case .glance: sets > 0
            case .name: !name.isEmpty
            case .plain: true // for a face at the bottom, or for stickers alone
            }
        }
    }

    /// One dot for each set, up to what fits. The first ones are warm-ups.
    public var setDots: (warmUps: Int, working: Int) {
        let most = 44, warm = min(warmUps, most)
        return (warm, min(sets - warmUps, most - warm))
    }

    /// What VoiceOver says for a look.
    public func spoken(_ look: ShareLook, in unit: WeightUnit) -> String {
        let volume = "\(volume(in: unit).formatted()) \(unit.rawValue)", count = "\(sets) \(sets == 1 ? "set" : "sets")"
        let facts: String? = switch look {
        case .split: split.map { "\($0.id): \($0.name)" }.joined(separator: ", ")
        case .volume: volume
        case .place: place.map { [$0.name, $0.coordinates].compactMap(\.self).joined(separator: ", ") } ?? "not added yet"
        case .lifts: lifts.prefix(3).map { "\($0.name), \($0.text)" }.joined(separator: ", ")
        case .sets: count
        case .muscles, .plain: nil
        case .glance: "\(seconds / 60) min, \(volume), \(count)"
        case .name: name
        }
        return [look.title, facts].compactMap(\.self).joined(separator: ": ")
    }
}
