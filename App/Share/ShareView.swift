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
    @State private var board: ShareBoard
    /// Before scaling, for finding the one under a finger.
    @State private var sizes: [ShareOverlay: CGSize] = [:]
    /// What the hand holds, as it was when it was touched.
    @State private var hold: Hold?
    @GestureState private var isHeld = false
    @State private var picked: PhotosPickerItem?
    @State private var showsCamera = false
    @State private var shared: SharedFile?
    @State private var done: String?
    @State private var error: String?
    @State private var isBusy = false

    init(card: ShareCard) {
        self.card = card
        _board = State(initialValue: ShareBoard(card.overlays))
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
        .onChange(of: isHeld) { _, isHeld in if !isHeld { hold = nil } } // also when iOS stops the gesture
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
            ShareCanvas(photo: photo, card: card, board: board, unit: unit, marked: isHeld ? board.selected : nil) { sizes[$0] = $1 }
                .scaleEffect(scale)
                .frame(width: ShareCanvas.size.width * scale, height: ShareCanvas.size.height * scale)
                .clipShape(.rect(cornerRadius: 24))
                .contentShape(.rect)
                .gesture(hands(scale))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Picture")
                .accessibilityValue(spoken)
                .accessibilityActions { if board.selected != nil { spokenActions } }
        }
    }

    /// One finger moves what it touches. Two fingers also size and turn it, and
    /// may start anywhere, because a small sticker has no room for both.
    private func hands(_ scale: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .simultaneously(with: MagnifyGesture(minimumScaleDelta: 0).simultaneously(with: RotateGesture(minimumAngleDelta: .zero)))
            .updating($isHeld) { _, isHeld, _ in isHeld = true }
            .onChanged { value in
                guard scale > 0 else { return } // the first layout can have no size yet
                if hold == nil {
                    if let start = value.first?.startLocation,
                       let touched = board.sticker(atX: start.x / scale, y: start.y / scale, sizes: sizes.mapValues { ($0.width, $0.height) }) {
                        board.select(touched)
                    }
                    guard let selected = board.selected, let sticker = board[selected] else { return }
                    hold = Hold(sticker: sticker)
                }
                // A finger that lifts first keeps what it did.
                if let drag = value.first { hold?.move = drag.translation }
                if let zoom = value.second?.first { hold?.zoom = zoom.magnification }
                if let turn = value.second?.second { hold?.turn = turn.rotation.degrees }
                guard let hold else { return }
                board.put(hold.sticker.changed(x: hold.move.width / scale, y: hold.move.height / scale, zoom: hold.zoom, turn: hold.turn))
            }
    }

    private struct Hold {
        let sticker: ShareSticker
        var move = CGSize.zero, zoom = 1.0, turn = 0.0
    }

    private var spoken: String {
        let names = board.stickers.map(\.overlay.title).formatted(.list(type: .and))
        return [photo == nil ? "No photo" : "With your photo", names].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// The same changes without a drag, a pinch or a twist.
    @ViewBuilder
    private var spokenActions: some View {
        let name = board.selected?.title ?? ""
        Button("Move \(name) up") { change { $0.changed(y: -48) } }
        Button("Move \(name) down") { change { $0.changed(y: 48) } }
        Button("Move \(name) left") { change { $0.changed(x: -48) } }
        Button("Move \(name) right") { change { $0.changed(x: 48) } }
        Button("Make \(name) bigger") { change { $0.changed(zoom: 1.2) } }
        Button("Make \(name) smaller") { change { $0.changed(zoom: 1 / 1.2) } }
        Button("Turn \(name) left") { change { $0.changed(turn: -15) } }
        Button("Turn \(name) right") { change { $0.changed(turn: 15) } }
        if board.stickers.count > 1, let next = board.stickers.first { Button("Change \(next.overlay.title) instead") { board.select(next.overlay) } }
    }

    private func change(_ make: (ShareSticker) -> ShareSticker) {
        guard let selected = board.selected, let sticker = board[selected] else { return }
        board.put(make(sticker))
    }

    // MARK: Buttons

    private var controls: some View {
        VStack(spacing: 12) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(card.overlays, id: \.self) { overlay in chip(overlay) }
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            Text("Drag to move. Pinch to size, twist to turn.").font(.flexFootnote).foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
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

    private func chip(_ overlay: ShareOverlay) -> some View {
        let isOn = board.has(overlay)
        return Button { board.toggle(overlay) } label: {
            HStack(spacing: 6) {
                // Color is never the only signal.
                Image(systemName: isOn ? "checkmark" : "plus").font(.flexFootnote).accessibilityHidden(true)
                Text(overlay.title).font(.flexSubheadlineMedium)
            }
            .foregroundStyle(isOn ? Theme.background : Theme.text)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(isOn ? Theme.text : Theme.surfaceRaised, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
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
            if await CameraPicker.isAllowed() { showsCamera = true } else { error = CameraPicker.notAllowed }
        }
    }

    // MARK: Pictures out

    private func picture() -> UIImage? {
        let renderer = ImageRenderer(content: ShareCanvas(photo: photo, card: card, board: board, unit: unit))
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
    static let size = CGSize(width: ShareBoard.width, height: ShareBoard.height)
    let photo: UIImage?
    let card: ShareCard
    let board: ShareBoard
    let unit: WeightUnit
    /// Gets a thin frame while a hand holds it. Never in the picture that is sent.
    var marked: ShareOverlay?
    var onSize: ((ShareOverlay, CGSize) -> Void)?

    var body: some View {
        ZStack {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill().frame(width: Self.size.width, height: Self.size.height).clipped()
                LinearGradient(colors: [.black.opacity(0.1), .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
            } else {
                Theme.background
                LinearGradient(colors: [.clear, Theme.surfaceRaised], startPoint: .top, endPoint: .bottom)
            }
            ForEach(board.stickers) { sticker in
                Snug(width: 300) { content(sticker.overlay) }
                    .shadow(color: .black.opacity(photo == nil ? 0 : 0.5), radius: 6)
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { onSize?(sticker.overlay, $0) }
                    .overlay {
                        if marked == sticker.overlay {
                            RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.8), style: StrokeStyle(lineWidth: 1 / sticker.scale, dash: [4, 4])).padding(-8)
                        }
                    }
                    .scaleEffect(sticker.scale)
                    .rotationEffect(.degrees(sticker.turn))
                    .position(x: sticker.x, y: sticker.y)
            }
            Text("FLEX").font(.flexHeadline).foregroundStyle(Theme.text).padding(24).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipped()
        .environment(\.colorScheme, .dark)
        .environment(\.dynamicTypeSize, .large)
    }

    @ViewBuilder
    private func content(_ overlay: ShareOverlay) -> some View {
        switch overlay {
        case .name: Text(card.name).font(.flexTitle).foregroundStyle(Theme.text).lineLimit(2)
        case .split: split
        case .stats: stats
        case .lifts: lifts(card.lifts.prefix(3))
        case .muscles: BodyPairView(muscles: card.muscles)
        case .record:
            VStack(alignment: .leading, spacing: 12) {
                Text("New best").font(.flexSubheadlineMedium).foregroundStyle(Theme.accent)
                lifts(card.records.prefix(2))
            }
        }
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

/// As wide as its content, up to a limit. A frame would take the whole width,
/// and a finger could then not reach what lies beside a small sticker.
private struct Snug: Layout {
    let width: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(ProposedViewSize(width: width, height: nil)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: width, height: nil))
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
