import FlexCore
import SwiftUI

/// Controls Apple Music, and opens the user's other audio apps (N5, S21).
struct MusicView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @AppStorage("audioApps") private var saved = AudioApp.text(AudioApp.usual)
    @State private var titleBottom: CGFloat = 0
    @State private var picksApps = LaunchOptions.current.detail == .musicApps
    @State private var missing: String?

    var body: some View {
        let music = model.music
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    DisplayTitle(lead: "Now", accent: "playing").largeTitle(bottom: $titleBottom)
                    PlayerCard(music: music)
                    if !music.playlists.isEmpty { playlists(music) }
                    apps
                }
                .padding(16)
                .headerPage()
            }
            .collapsingHeader("Music", below: titleBottom)
            .profileButton()
            .tabBarRoom()
            .background(ScreenBackground())
        }
        .followsMusic(music)
        .task(id: music.isAllowed) { await music.loadPlaylists() }
        .sheet(isPresented: $picksApps) { AudioAppPicker(saved: $saved) }
        .errorAlert($missing, title: "That app did not open")
    }

    private func playlists(_ music: MusicModel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Playlists").font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
            LazyVStack(spacing: 0) {
                ForEach(music.playlists) { list in
                    Button { music.play(list) } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(list.name).font(.flexHeadline).foregroundStyle(Theme.text)
                                Text("\(list.songs) \(list.songs == 1 ? "song" : "songs")").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "play.fill").foregroundStyle(Theme.accentText).accessibilityHidden(true)
                        }
                        .frame(minHeight: 56)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Plays it")
                }
            }
            .card()
        }
    }

    private var apps: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Other apps").font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
            ForEach(AudioApp.read(saved), id: \.self) { app in
                Button { open(app) } label: {
                    HStack {
                        Text(app.title).font(.flexHeadline).foregroundStyle(Theme.text)
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.right").foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
                    }
                    .frame(minHeight: 28)
                    .card()
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open \(app.title)")
            }
            Button("Choose apps") { picksApps = true }.buttonStyle(SecondaryButtonStyle())
        }
    }

    private func open(_ app: AudioApp) {
        guard let link = URL(string: app.link) else { return }
        openURL(link) { accepted in if !accepted { missing = "\(app.title) is not on this iPhone." } }
    }
}

/// The song, and back, play and next. Also shown over a running workout.
struct PlayerCard: View {
    @Environment(\.openURL) private var openURL
    let music: MusicModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch music.isAllowed {
            case true?:
                song
                buttons
            case false?:
                Text("FLEX may not use Apple Music. You can allow it in Settings.").foregroundStyle(Theme.textSecondary)
                Button("Open Settings") { if let link = URL(string: UIApplication.openSettingsURLString) { openURL(link) } }.buttonStyle(SecondaryButtonStyle())
            case nil:
                Text("Play, pause and skip Apple Music without leaving your workout.").foregroundStyle(Theme.textSecondary)
                Button("Connect Apple Music") { Task { await music.askPermission() } }.buttonStyle(PrimaryButtonStyle())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var song: some View {
        HStack(spacing: 16) {
            Group {
                if let art = music.song?.art {
                    Image(uiImage: art).resizable().scaledToFill()
                } else {
                    Image(systemName: "music.note").font(.system(size: 28)).foregroundStyle(Theme.textSecondary)
                }
            }
            .frame(width: 72, height: 72)
            .background(Theme.surfaceRaised)
            .clipShape(.rect(cornerRadius: 12))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(music.song?.title ?? "Nothing playing").font(.flexHeadline).foregroundStyle(Theme.text).lineLimit(2)
                let artist = music.song?.artist ?? "Pick a playlist, or start a song in the Music app."
                if !artist.isEmpty { Text(artist).font(.flexSubheadline).foregroundStyle(Theme.textSecondary).lineLimit(3) }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var buttons: some View {
        HStack(spacing: 28) {
            button("Previous song", "backward.fill") { music.previous() }
            Button { music.toggle() } label: {
                Image(systemName: music.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 64, height: 64)
                    .background(Theme.accent, in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(music.isPlaying ? "Pause music" : "Play music")
            button("Next song", "forward.fill") { music.next() }
        }
        .frame(maxWidth: .infinity)
    }

    private func button(_ label: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 22)).foregroundStyle(Theme.text).frame(width: 56, height: 56).contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Over a running workout, whose clocks go on (N5).
struct MusicSheet: View {
    @Environment(\.dismiss) private var dismiss
    let music: MusicModel

    var body: some View {
        NavigationStack {
            ScrollView { PlayerCard(music: music).padding(16) }
                .background(ScreenBackground())
                .navigationTitle("Music")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .flexStyle()
        .followsMusic(music)
        .presentationDetents([.medium, .large])
    }
}

private struct AudioAppPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var saved: String

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(AudioApp.allCases, id: \.self) { app in
                        Toggle(app.title, isOn: Binding(
                            get: { AudioApp.read(saved).contains(app) },
                            set: { isOn in saved = AudioApp.text(AudioApp.read(saved).filter { $0 != app } + (isOn ? [app] : [])) }
                        ))
                        .foregroundStyle(Theme.text)
                    }
                } footer: {
                    Text("FLEX opens these apps. iOS lets it control only Apple Music.").foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
            }
            .flexList()
            .navigationTitle("Audio apps")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .flexStyle()
    }
}

private struct FollowsMusic: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    let music: MusicModel

    private struct Reason: Equatable { let isActive: Bool, isAllowed: Bool? }

    func body(content: Content) -> some View {
        // Again after the app was away, when the song may have changed.
        content.task(id: Reason(isActive: scenePhase == .active, isAllowed: music.isAllowed)) {
            if scenePhase == .active { await music.follow() }
        }
    }
}

private extension View {
    func followsMusic(_ music: MusicModel) -> some View { modifier(FollowsMusic(music: music)) }
}
