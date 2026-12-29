import AVFoundation
import FlexCore
import PhotosUI
import SwiftUI

/// A photo with the workout on top, for a story (S13, S20). Without a photo it is FLEX's own background.
struct ShareView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    let card: ShareCard
    @State private var photo: UIImage?
    @State private var overlay: ShareOverlay
    @State private var spot = ShareSpot()
    @State private var drag = CGSize.zero
    @State private var picked: PhotosPickerItem?
    @State private var showsCamera = false
    @State private var shared: SharedFile?
    @State private var done: String?
    @State private var error: String?
    @State private var isBusy = false

    init(card: ShareCard) {
        self.card = card
        _overlay = State(initialValue: card.overlays.first ?? .stats)
    }

    private struct SharedFile: Identifiable { let id = UUID(), file: URL }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                preview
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
            CameraPicker { image in
                showsCamera = false
                if let image { use(image) }
            }
            .ignoresSafeArea()
        }
        .sheet(item: $shared, onDismiss: SharePicture.clean) { ShareSheet(items: [$0.file]) }
        .errorAlert($error, title: "That did not work")
    }

    // MARK: The picture

    private var preview: some View {
        GeometryReader { space in
            let scale = min(space.size.width / ShareCanvas.size.width, space.size.height / ShareCanvas.size.height)
            ShareCanvas(photo: photo, card: card, overlay: overlay, spot: dragged(scale), unit: unit)
                .scaleEffect(scale)
                .frame(width: ShareCanvas.size.width * scale, height: ShareCanvas.size.height * scale)
                .clipShape(.rect(cornerRadius: 24))
                .contentShape(.rect)
                .gesture(
                    DragGesture()
                        .onChanged { drag = $0.translation }
                        .onEnded { _ in
                            spot = dragged(scale)
                            drag = .zero
                        }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Picture, \(overlay.title)")
                .accessibilityValue(photo == nil ? "No photo" : "With your photo")
                .accessibilityHint("Swipe up or down to move the text")
                .accessibilityAdjustableAction { spot = spot.moved(x: 0, y: $0 == .increment ? -0.1 : 0.1) }
        }
    }

    /// The first layout can have no size yet, and a drag divided by zero is not a place.
    private func dragged(_ scale: CGFloat) -> ShareSpot {
        guard scale > 0 else { return spot }
        return spot.moved(x: drag.width / (ShareCanvas.size.width * scale), y: drag.height / (ShareCanvas.size.height * scale))
    }

    // MARK: Buttons

    private var controls: some View {
        VStack(spacing: 12) {
            Picker("On the picture", selection: $overlay) {
                ForEach(card.overlays, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            HStack(spacing: 12) {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    round("Take a photo", "camera") { openCamera() }
                }
                PhotosPicker(selection: $picked, matching: .images) { RoundIcon("photo.on.rectangle") }.accessibilityLabel("Pick a photo")
                round("Save to Photos", "square.and.arrow.down") { save() }
                if Instagram.isReady { round("Instagram Story", "circle.dashed") { sendToInstagram() } }
                round("Strava", "figure.run") { sendToStrava() }
            }
            .disabled(isBusy)
            if let done { Text(done).font(.flexFootnote).foregroundStyle(Theme.textSecondary) }
            Button("Share") { share() }.buttonStyle(PrimaryButtonStyle()).disabled(isBusy)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func round(_ label: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { RoundIcon(symbol) }.buttonStyle(.plain).accessibilityLabel(label)
    }

    // MARK: Photos in

    private func load(_ item: PhotosPickerItem) {
        Task {
            guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                return error = "FLEX could not open that photo."
            }
            use(image)
        }
    }

    /// A smaller copy, because a photo can have 48 million dots and a story shows two million.
    private func use(_ image: UIImage) {
        Task {
            let target = CGSize(width: ShareCanvas.size.width * SharePicture.scale, height: ShareCanvas.size.height * SharePicture.scale)
            let fill = max(target.width / max(image.size.width, 1), target.height / max(image.size.height, 1))
            let size = CGSize(width: image.size.width * fill, height: image.size.height * fill)
            photo = await image.byPreparingThumbnail(ofSize: size) ?? image
            done = nil
        }
    }

    private func openCamera() {
        Task {
            if await AVCaptureDevice.requestAccess(for: .video) {
                showsCamera = true
            } else {
                error = "FLEX may not use the camera. You can allow it in Settings, or pick a photo instead."
            }
        }
    }

    // MARK: Pictures out

    private func picture() -> UIImage? {
        let renderer = ImageRenderer(content: ShareCanvas(photo: photo, card: card, overlay: overlay, spot: spot, unit: unit))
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

/// Always drawn at one size, so the picture that is sent looks like the preview.
struct ShareCanvas: View {
    static let size = CGSize(width: 360, height: 640)
    let photo: UIImage?
    let card: ShareCard
    let overlay: ShareOverlay
    let spot: ShareSpot
    let unit: WeightUnit

    var body: some View {
        ZStack {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill().frame(width: Self.size.width, height: Self.size.height).clipped()
                LinearGradient(colors: [.black.opacity(0.1), .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
            } else {
                Theme.background
                LinearGradient(colors: [.clear, Theme.surfaceRaised], startPoint: .top, endPoint: .bottom)
            }
            content
                .shadow(color: .black.opacity(photo == nil ? 0 : 0.5), radius: 6)
                .frame(width: 300)
                .position(x: spot.x * Self.size.width, y: spot.y * Self.size.height)
            Text("FLEX").font(.flexHeadline).foregroundStyle(Theme.text).padding(24).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipped()
        .environment(\.colorScheme, .dark)
        .environment(\.dynamicTypeSize, .large)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(card.name).font(.flexTitle).foregroundStyle(Theme.text).lineLimit(2)
            switch overlay {
            case .split: split
            case .stats: stats
            case .lifts: lifts(card.lifts.prefix(3))
            case .muscles: BodyPairView(muscles: card.muscles).frame(height: 200)
            case .record:
                Text("New best").font(.flexSubheadlineMedium).foregroundStyle(Theme.accent)
                lifts(card.records.prefix(2))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// At most seven lines, so a long rotation still fits.
    private var split: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 16, verticalSpacing: 8) {
            ForEach(card.split.prefix(7)) { day in
                GridRow {
                    Text(day.id).font(.flexFootnote).foregroundStyle(Theme.text)
                    Text(day.name).font(.flexHeadline).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
        }
    }

    private var stats: some View {
        let volume = card.volume(in: unit)
        return Grid(alignment: .leading, horizontalSpacing: 32, verticalSpacing: 12) {
            GridRow {
                fact("Time", card.seconds < 60 ? "\(card.seconds) s" : "\(card.seconds / 60) min")
                fact(volume > 0 ? "Volume" : "Date", volume > 0 ? "\(volume.formatted()) \(unit.rawValue)" : card.day.text(.short))
            }
            GridRow {
                fact("Sets", "\(card.sets)")
                fact("Exercises", "\(card.exercises)")
            }
        }
    }

    private func fact(_ name: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.flexFootnote).foregroundStyle(Theme.text)
            Text(value).font(.flexReps).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.6)
        }
    }

    private func lifts(_ lifts: ArraySlice<ShareCard.Lift>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(lifts) { lift in
                VStack(alignment: .leading, spacing: 0) {
                    Text(lift.name).font(.flexFootnote).foregroundStyle(Theme.text).lineLimit(1)
                    Text(lift.text).font(.flexReps).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.6)
                }
            }
        }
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
