import Foundation

/// An audio app that the Music tab can open (S21). iOS lets FLEX open them, not control them.
public enum AudioApp: String, CaseIterable, Sendable {
    case spotify, audible, appleMusic, youTubeMusic, amazonMusic, tidal, soundCloud, podcasts, pocketCasts, overcast

    public var title: String {
        switch self {
        case .spotify: "Spotify"
        case .audible: "Audible"
        case .appleMusic: "Apple Music"
        case .youTubeMusic: "YouTube Music"
        case .amazonMusic: "Amazon Music"
        case .tidal: "TIDAL"
        case .soundCloud: "SoundCloud"
        case .podcasts: "Apple Podcasts"
        case .pocketCasts: "Pocket Casts"
        case .overcast: "Overcast"
        }
    }

    /// Opens the app. Only a check on a real iPhone shows that each one still works.
    public var link: String {
        switch self {
        case .spotify: "spotify://"
        case .audible: "audible://"
        case .appleMusic: "music://"
        case .youTubeMusic: "youtubemusic://"
        case .amazonMusic: "amznmp3://"
        case .tidal: "tidal://"
        case .soundCloud: "soundcloud://"
        case .podcasts: "podcasts://"
        case .pocketCasts: "pktc://"
        case .overcast: "overcast://"
        }
    }

    public static let usual: [AudioApp] = [.spotify, .audible]

    /// The setting is saved as text: "spotify,audible". Unknown names are left out.
    public static func read(_ text: String) -> [AudioApp] {
        let names = Set(text.split(separator: ",").map(String.init))
        return allCases.filter { names.contains($0.rawValue) }
    }

    public static func text(_ apps: some Collection<AudioApp>) -> String {
        allCases.filter(apps.contains).map(\.rawValue).joined(separator: ",")
    }
}
