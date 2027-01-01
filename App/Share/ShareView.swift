import FlexCore
import PhotosUI
import SwiftUI

/// A photo with the workout on top, for a story (S13, S20). Without a photo it is FLEX's own background.
struct ShareView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.bodySex) private var sex
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @Environment(AppModel.self) private var model
    /// With the place, once FLEX knows it.
    @State private var card: ShareCard
    @State private var shot: CameraShot?
    @State private var photo: UIImage?
    @State private var look: ShareLook?
    @State private var board = ShareBoard()
    @State private var isPlacing = false
    @State private var showsStickers = false
    @State private var picked: PhotosPickerItem?
    @State private var showsCamera = false
    @State private var shared: SharedFile?
    @State private var done: String?
    @State private var error: String?
    @State private var isBusy = false
    @State private var mayHint = true

    /// What the camera of "Post to story" brings along.
    struct Start {
        var shot: CameraShot?
        var photo: UIImage?
        var error: String?
    }

    init(card: ShareCard, start: Start = Start()) {
        var card = card
        card.offersPlace = card.isFresh(at: .now) || LaunchOptions.current.detail == .sharePlace
        _card = State(initialValue: card)
        _shot = State(initialValue: start.shot)
        _photo = State(initialValue: start.photo)
        _error = State(initialValue: start.error)
        _look = State(initialValue: card.looks.first)
    }

    private struct SharedFile: Identifiable { let id = UUID(), file: URL, image: UIImage }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if isPlacing {
                    StickerEditor(photo: photo, card: card, unit: unit, look: look, board: $board) { showsStickers = true }
                    Button("Done") { isPlacing = false }.buttonStyle(PrimaryButtonStyle()).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                } else {
                    LookPager(photo: photo, card: card, unit: unit, look: $look, board: board, mayHint: $mayHint)
                    controls
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ScreenBackground())
            .navigationTitle(isPlacing ? "Stickers" : "Share")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .flexStyle()
        .onChange(of: picked) { _, item in if let item { load(item) } }
        .fullScreenCover(isPresented: $showsCamera) {
            StoryCameraView { result in
                showsCamera = false
                switch result {
                case .shot(let taken): use(taken)
                case .library(let item): load(item)
                case .closed: break
                }
            }
        }
        .task {
            // Only where the user allowed it before, or saved the gym's place. No question here.
            if card.place == nil { card.place = await model.finder.place(of: card) }
        }
        .task {
            if LaunchOptions.current.detail == .sharePlace { look = .place }
            if LaunchOptions.current.detail == .shareMuscles { look = .muscles }
            if LaunchOptions.current.detail == .shareStickers { showsStickers = true }
        }
        .sheet(isPresented: $showsStickers) { StickerSheet(card: card, look: look, board: $board) }
        .onChange(of: board.stickers.count) { old, new in if new > old { isPlacing = true } } // a new one is ready to drag
        .sheet(item: $shared, onDismiss: SharePicture.clean) { shared in
            ShareSheet(items: [shared.file]) {
                Task { if await keep(shared.image) { done = "It is on your calendar in Logs too" } }
            }
        }
        .errorAlert($error, title: "That did not work")
    }

    // MARK: Buttons

    private var controls: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                if StoryCameras.isAvailable {
                    round("Take a photo", "camera") { openCamera() }
                }
                PhotosPicker(selection: $picked, matching: .images) { RoundIcon("photo.on.rectangle") }.accessibilityLabel("Pick a photo")
                if shot?.small != nil {
                    round("Swap the two pictures", "arrow.triangle.2.circlepath") {
                        guard var taken = shot else { return }
                        taken.swap()
                        use(taken)
                    }
                }
                Button { showsStickers = true } label: { RoundIcon("icon-sticker", isOurs: true) }.buttonStyle(.plain).accessibilityLabel("Stickers")
                round("Save to Photos", "square.and.arrow.down") { save() }
                if Instagram.isReady { round("Instagram Story", "circle.dashed") { sendToInstagram() } }
                round("Strava", "figure.run") { sendToStrava() }
            }
            .disabled(isBusy || needsPlace)
            if let done { Text(done).font(.flexFootnote).foregroundStyle(Theme.textSecondary) }
            if needsPlace {
                Button("Add your location") { addPlace() }.buttonStyle(PrimaryButtonStyle()).disabled(isBusy)
            } else {
                Button("Share") { share() }.buttonStyle(PrimaryButtonStyle()).disabled(isBusy)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func round(_ label: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { RoundIcon(symbol) }.buttonStyle(.plain).accessibilityLabel(label)
    }

    // MARK: Location

    /// The location look is up, and there is nothing on it yet.
    private var needsPlace: Bool { look == .place && card.place == nil }

    private func addPlace() {
        isBusy = true
        Task {
            await model.finder.allow()
            let place = LaunchOptions.current.detail == .sharePlace ? Self.demoPlace : await model.finder.place(of: card)
            isBusy = false
            if let place { return card.place = place }
            error = model.finder.access == .refused
                ? "Location is off for FLEX. Turn it on in Settings."
                : "Your iPhone could not find where you are. Try again near a window, or pick another look."
        }
    }

    /// The demo's workouts are days old, so their place would not show.
    private static let demoPlace = StoryPlace(name: "Home Planet Fitness", latitude: 40.75, longitude: -73.98)

    // MARK: Photos in

    private func load(_ item: PhotosPickerItem) {
        Task {
            guard let image = await SharePicture.load(item) else { return error = SharePicture.unreadable }
            (shot, photo, done) = (nil, image, nil)
        }
    }

    private func use(_ taken: CameraShot) {
        shot = taken
        Task {
            photo = await taken.picture()
            done = nil
        }
    }

    private func openCamera() {
        Task {
            if await StoryCameras.isAllowed() { showsCamera = true } else { error = CameraPicker.notAllowed }
        }
    }

    // MARK: Pictures out

    private func picture(_ look: ShareLook?) -> UIImage? {
        let content = ShareCanvas(photo: photo, card: card, look: look, board: board, unit: unit)
        let renderer = ImageRenderer(content: content.environment(\.bodySex, sex)) // it knows nothing of this screen
        renderer.scale = SharePicture.scale // 1080 × 1920
        renderer.isOpaque = true
        return renderer.uiImage
    }

    /// The new picture has none of the photo's own data, such as its place.
    private func send(_ action: @escaping (UIImage) async throws -> String?) {
        guard !isBusy else { return }
        guard let image = picture(look) else { return error = "FLEX could not make the picture." }
        isBusy = true
        done = nil
        Task {
            do { done = try await action(image) } catch { self.error = error.localizedDescription }
            isBusy = false
        }
    }

    /// Keeps a copy for the month in Logs (C16). It never has the location on it, because
    /// that stays out of FLEX's data and exports.
    private func keep(_ image: UIImage) async -> Bool {
        guard let session = card.sessionId else { return false }
        guard let copy = look == .place ? picture(photo == nil ? .name : .plain) : image else { return false }
        do { return try await model.keepStory(copy, of: session) } catch {
            self.error = "FLEX could not keep a copy for your calendar."
            return false
        }
    }

    private func share() {
        send { image in
            shared = SharedFile(file: try await SharePicture.file(image), image: image)
            return nil
        }
    }

    private func save() {
        send { image in
            try await SharePicture.saveToPhotos(image)
            return await keep(image) ? "Saved to Photos and your calendar" : "Saved to Photos"
        }
    }

    private func sendToInstagram() {
        send { image in
            guard let link = await Instagram.prepare(image) else { throw SharePicture.Failure.noPicture }
            open(link, "Instagram")
            _ = await keep(image)
            return nil
        }
    }

    /// Strava takes no picture from other apps, so it goes through Photos.
    private func sendToStrava() {
        send { image in
            try await SharePicture.saveToPhotos(image)
            UIPasteboard.general.string = card.caption(in: unit)
            if let link = URL(string: "strava://") { open(link, "Strava") }
            _ = await keep(image)
            return "Saved to Photos, and the caption is copied"
        }
    }

    private func open(_ link: URL, _ name: String) {
        openURL(link) { accepted in if !accepted { error = "\(name) is not on this iPhone." } }
    }
}

/// A view of its own, because a photo picker makes its label outside the main actor.
private struct RoundIcon: View {
    private let symbol: String

    /// One of FLEX's own icons, where Apple has none.
    private let isOurs: Bool

    nonisolated init(_ symbol: String, isOurs: Bool = false) { (self.symbol, self.isOurs) = (symbol, isOurs) }

    var body: some View {
        Group {
            if isOurs {
                Image(symbol).resizable().interpolation(.high).frame(width: 24, height: 24)
            } else {
                Image(systemName: symbol).font(.system(size: 20))
            }
        }
        .foregroundStyle(Theme.text)
        .frame(width: 52, height: 52)
        .background(Theme.surfaceRaised, in: .circle)
        .contentShape(.circle)
    }
}

/// Opens the camera for a workout: on the finish screen, and later on its page in Logs.
struct StoryButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "plus.circle").font(.system(size: 22, weight: .semibold)).accessibilityHidden(true)
                Text("Post to story")
            }
        }
        .buttonStyle(PrimaryButtonStyle())
    }
}
