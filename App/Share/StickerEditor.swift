import FlexCore
import SwiftUI

/// Stickers on top of a look, that the user drags, sizes and turns (S13).
struct StickerEditor: View {
    let photo: UIImage?
    let card: ShareCard
    let unit: WeightUnit
    let look: ShareLook?
    @Binding var board: ShareBoard
    let onAdd: () -> Void
    /// Before scaling, for finding the one under a finger.
    @State private var sizes: [StickerKind: CGSize] = [:]
    /// What the hand holds, as it was when it was touched.
    @State private var hold: Hold?
    @GestureState private var isHeld = false

    var body: some View {
        VStack(spacing: 12) {
            preview
            Text("Drag to move. Pinch to size, twist to turn.").font(.flexFootnote).foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
            HStack(spacing: 12) {
                Button("Add sticker") { onAdd() }.buttonStyle(SecondaryButtonStyle())
                if let selected = board.selected {
                    Button { board.toggle(selected) } label: {
                        Image(systemName: "trash").font(.system(size: 20)).foregroundStyle(Theme.text)
                            .frame(width: 52, height: 52).background(Theme.surfaceRaised, in: .circle).contentShape(.circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove \(selected.title)")
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .onChange(of: isHeld) { _, isHeld in if !isHeld { hold = nil } } // also when iOS stops the gesture
    }

    private var preview: some View {
        GeometryReader { space in
            let scale = min(space.size.width / ShareCanvas.size.width, space.size.height / ShareCanvas.size.height)
            ShareCanvas(photo: photo, card: card, look: look, board: board, unit: unit, marked: isHeld ? board.selected : nil) { sizes[$0] = $1 }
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
        let names = board.stickers.map(\.kind.title).formatted(.list(type: .and))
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
        if board.stickers.count > 1, let next = board.stickers.first { Button("Change \(next.kind.title) instead") { board.select(next.kind) } }
    }

    private func change(_ make: (ShareSticker) -> ShareSticker) {
        guard let selected = board.selected, let sticker = board[selected] else { return }
        board.put(make(sticker))
    }
}

/// Every sticker, in a sheet that slides up over the picture (S13). One tap adds
/// a sticker and closes the sheet, and a tap on one that is used takes it away.
struct StickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let card: ShareCard
    let look: ShareLook?
    @Binding var board: ShareBoard

    var body: some View {
        let overlays = card.stickers(on: look)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                Text("Stickers").font(.flexHeadline).frame(maxWidth: .infinity).accessibilityAddTraits(.isHeader)
                ForEach(StickerArt.Style.allCases, id: \.self) { style in
                    heading(style.title)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 16) {
                        ForEach(style.all, id: \.self) { art in drawing(art) }
                    }
                }
                if !overlays.isEmpty {
                    heading("Workout")
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) { ForEach(overlays, id: \.self) { chip($0) } }
                        VStack(alignment: .leading, spacing: 8) { ForEach(overlays, id: \.self) { chip($0) } }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 28)
            .padding(.bottom, 24)
        }
        .foregroundStyle(Theme.text)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .presentationDetents([.fraction(0.75), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(.ultraThinMaterial)
        .environment(\.colorScheme, .dark) // white dots need it
        .preferredColorScheme(.dark)
    }

    private func heading(_ title: String) -> some View {
        Text(title).font(.flexTitle).padding(.top, 12).accessibilityAddTraits(.isHeader)
    }

    private func toggle(_ kind: StickerKind) {
        let isNew = !board.has(kind)
        board.toggle(kind)
        if isNew { dismiss() }
    }

    private func chip(_ overlay: ShareOverlay) -> some View {
        let isOn = board.has(.overlay(overlay))
        return Button { toggle(.overlay(overlay)) } label: {
            HStack(spacing: 6) {
                // Color is never the only signal.
                Image(systemName: isOn ? "checkmark" : "plus").font(.flexFootnote).accessibilityHidden(true)
                Text(overlay.title).font(.flexSubheadlineMedium)
            }
            .foregroundStyle(isOn ? Theme.background : Theme.text)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(isOn ? Theme.text : Theme.text.opacity(0.14), in: .capsule) // the sheet itself is grey
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// A small copy of the picture, so 24 large ones are never in memory at once.
    private func drawing(_ art: StickerArt) -> some View {
        let isOn = board.has(.art(art))
        return Button { toggle(.art(art)) } label: {
            Image(art.image + "-small").resizable().scaledToFit()
                .frame(maxWidth: .infinity)
                .overlay(alignment: .topTrailing) {
                    if isOn { Image(systemName: "checkmark.circle.fill").font(.system(size: 20)).foregroundStyle(Theme.background, Theme.accent) }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(art.title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Always drawn at one size, so the picture that is sent looks like the preview.
struct ShareCanvas: View {
    static let size = CGSize(width: ShareBoard.width, height: ShareBoard.height)
    let photo: UIImage?
    let card: ShareCard
    let look: ShareLook?
    let board: ShareBoard
    let unit: WeightUnit
    /// Gets a thin frame while a hand holds it. Never in the picture that is sent.
    var marked: StickerKind?
    var onSize: ((StickerKind, CGSize) -> Void)?

    var body: some View {
        ZStack {
            PhotoBack(photo: photo)
            if let look { LookLayer(look: look, card: card, unit: unit, hasPhoto: photo != nil) }
            StickerLayer(card: card, board: board, unit: unit, hasPhoto: photo != nil, marked: marked, onSize: onSize)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipped()
    }
}

/// The stickers alone. They stay in place while the looks slide by below.
struct StickerLayer: View {
    let card: ShareCard
    let board: ShareBoard
    let unit: WeightUnit
    let hasPhoto: Bool
    var marked: StickerKind?
    var onSize: ((StickerKind, CGSize) -> Void)?

    var body: some View {
        ZStack {
            ForEach(board.stickers) { sticker in
                Snug(width: 300) { content(sticker.kind) }
                    .shadow(color: .black.opacity(hasPhoto && !sticker.kind.isDots ? 0.5 : 0), radius: 6) // it would fill the gaps between dots
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { onSize?(sticker.kind, $0) }
                    .overlay {
                        if marked == sticker.kind {
                            RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.8), style: StrokeStyle(lineWidth: 1 / sticker.scale, dash: [4, 4])).padding(-8)
                        }
                    }
                    .scaleEffect(sticker.scale)
                    .rotationEffect(.degrees(sticker.turn))
                    .position(x: sticker.x, y: sticker.y)
            }
        }
        .frame(width: ShareCanvas.size.width, height: ShareCanvas.size.height)
        .clipped()
        .environment(\.colorScheme, .dark)
        .environment(\.dynamicTypeSize, .large)
    }

    @ViewBuilder
    private func content(_ kind: StickerKind) -> some View {
        switch kind {
        case .art(let art): Image(art.image).resizable().scaledToFit().frame(width: 150, height: 150)
        case .overlay(let overlay): content(overlay)
        }
    }

    @ViewBuilder
    private func content(_ overlay: ShareOverlay) -> some View {
        switch overlay {
        case .name: Text(card.name).font(.flexTitle).foregroundStyle(Theme.text).lineLimit(2)
        case .split: EmptyView() // a look of its own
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
