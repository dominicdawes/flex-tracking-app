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
    /// From the finish screen: the picture comes first.
    var startsWithCamera = false
    @State private var shot: CameraShot?
    @State private var hasStarted = false
    @State private var photo: UIImage?
    @State private var look: ShareLook?
    @State private var board: ShareBoard
    @State private var picked: PhotosPickerItem?
    @State private var showsCamera = false
    @State private var shared: SharedFile?
    @State private var done: String?
    @State private var error: String?
    @State private var isBusy = false

    init(card: ShareCard, startsWithCamera: Bool = false) {
        var card = card
        card.offersPlace = card.isFresh(at: .now) || LaunchOptions.current.detail == .sharePlace
        _card = State(initialValue: card)
        self.startsWithCamera = startsWithCamera
        _look = State(initialValue: card.looks.first)
        _board = State(initialValue: ShareBoard(card.overlays))
    }

    /// Stickers to drag, size and turn (S13). They are built, and come back in 1.5.
    private static let hasStickers = false

    private struct SharedFile: Identifiable { let id = UUID(), file: URL }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if Self.hasStickers {
                    StickerEditor(photo: photo, card: card, unit: unit, board: $board)
                } else {
                    LookPager(photo: photo, card: card, unit: unit, look: $look)
                }
                controls
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(ScreenBackground())
            .navigationTitle("Share")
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
            guard !hasStarted, startsWithCamera || LaunchOptions.current.detail == .storyCamera else { return }
            hasStarted = true
            if StoryCameras.isAvailable, StoryCameras.mayAsk { openCamera() }
        }
        .sheet(item: $shared, onDismiss: SharePicture.clean) { ShareSheet(items: [$0.file]) }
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
            guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                return error = "FLEX could not open that photo."
            }
            use(image)
        }
    }

    private func use(_ taken: CameraShot) {
        shot = taken
        Task {
            photo = await taken.picture()
            done = nil
        }
    }

    /// A smaller copy, because a photo can have 48 million dots and a story shows two million.
    private func use(_ image: UIImage) {
        Task {
            let target = CGSize(width: ShareCanvas.size.width * SharePicture.scale, height: ShareCanvas.size.height * SharePicture.scale)
            let fill = max(target.width / max(image.size.width, 1), target.height / max(image.size.height, 1))
            let size = CGSize(width: image.size.width * fill, height: image.size.height * fill)
            shot = nil
            photo = await image.byPreparingThumbnail(ofSize: size) ?? image
            done = nil
        }
    }

    private func openCamera() {
        Task {
            if await StoryCameras.isAllowed() { showsCamera = true } else { error = CameraPicker.notAllowed }
        }
    }

    // MARK: Pictures out

    private func picture() -> UIImage? {
        let content = Group {
            if Self.hasStickers {
                ShareCanvas(photo: photo, card: card, board: board, unit: unit)
            } else {
                ZStack {
                    PhotoBack(photo: photo)
                    if let look { LookLayer(look: look, card: card, unit: unit, hasPhoto: photo != nil) }
                }
            }
        }
        let renderer = ImageRenderer(content: content.environment(\.bodySex, sex)) // it knows nothing of this screen
        renderer.scale = SharePicture.scale // 1080 × 1920
        renderer.isOpaque = true
        return renderer.uiImage
    }

    /// The new picture has none of the photo's own data, such as its place.
    private func send(_ action: @escaping (UIImage) async throws -> String?) {
        guard !isBusy else { return }
        guard let image = picture() else { return error = "FLEX could not make the picture." }
        isBusy = true
        done = nil
        Task {
            do { done = try await action(image) } catch { self.error = error.localizedDescription }
            isBusy = false
        }
    }

    private func share() {
        send { image in
            shared = SharedFile(file: try await SharePicture.file(image))
            return nil
        }
    }

    private func save() {
        send { image in
            try await SharePicture.saveToPhotos(image)
            return "Saved to Photos"
        }
    }

    private func sendToInstagram() {
        send { image in
            guard let link = await Instagram.prepare(image) else { throw SharePicture.Failure.noPicture }
            open(link, "Instagram")
            return nil
        }
    }

    /// Strava takes no picture from other apps, so it goes through Photos.
    private func sendToStrava() {
        send { image in
            try await SharePicture.saveToPhotos(image)
            UIPasteboard.general.string = card.caption(in: unit)
            if let link = URL(string: "strava://") { open(link, "Strava") }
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

    nonisolated init(_ symbol: String) { self.symbol = symbol }

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 20))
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
