import FlexCore
import SwiftUI

/// The photo as a card. It stays still while the user swipes sideways between looks (C12).
struct LookPager: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let photo: UIImage?
    let card: ShareCard
    let unit: WeightUnit
    @Binding var look: ShareLook?
    let board: ShareBoard
    /// Whether this opening of the screen may still show that there is more to swipe to.
    @Binding var mayHint: Bool
    @AppStorage(Self.swipedKey) private var timesSwiped = 0
    @State private var showsHint = false
    @State private var hasSwiped = false
    /// How far the next look peeks in, from 0 to 1.
    @State private var peek: CGFloat = 0

    private static let swipedKey = "looksSwiped"
    /// After this many posts with a swipe, the user knows.
    private static let enough = 3

    var body: some View {
        let looks = card.looks
        VStack(spacing: 12) {
            GeometryReader { space in
                let scale = max(0.01, min(space.size.width / ShareCanvas.size.width, space.size.height / ShareCanvas.size.height))
                let size = CGSize(width: ShareCanvas.size.width * scale, height: ShareCanvas.size.height * scale)
                ZStack {
                    PhotoBack(photo: photo).scaleEffect(scale).frame(width: size.width, height: size.height)
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: 0) {
                            ForEach(looks) { look in
                                LookLayer(look: look, card: card, unit: unit, hasPhoto: photo != nil)
                                    .scaleEffect(scale)
                                    .frame(width: size.width, height: size.height)
                            }
                        }
                        .scrollTargetLayout()
                        // Inside the scroll view: moving the view itself would pull it from under a finger and undo the swipe.
                        .opacity(1 - 0.4 * peek)
                        .offset(x: -size.width / 4 * peek)
                    }
                    .scrollTargetBehavior(.paging)
                    .scrollPosition(id: $look)
                    .scrollIndicators(.hidden)
                    .onScrollPhaseChange { _, phase in if phase == .interacting { swiped() } }
                    if showsHint, let next = next(in: looks) {
                        LookLayer(look: next, card: card, unit: unit, hasPhoto: photo != nil)
                            .scaleEffect(scale)
                            .frame(width: size.width, height: size.height)
                            .opacity(0.7 * peek)
                            .offset(x: size.width * (1 - peek / 4))
                            .allowsHitTesting(false)
                    }
                    StickerLayer(card: card, board: board, unit: unit, hasPhoto: photo != nil)
                        .scaleEffect(scale).frame(width: size.width, height: size.height).allowsHitTesting(false)
                    if showsHint { SwipeHint().transition(.opacity).allowsHitTesting(false) }
                }
                .frame(width: size.width, height: size.height)
                .clipShape(.rect(cornerRadius: 24))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Picture")
            .accessibilityValue("\(photo == nil ? "No photo" : "With your photo"), \(look.map { card.spoken($0, in: unit) } ?? "")\(board.stickers.isEmpty ? "" : ", with \(board.stickers.map(\.kind.title).formatted(.list(type: .and)))")")
            .accessibilityHint("Swipe up or down for another look")
            .accessibilityAdjustableAction { move($0 == .increment ? 1 : -1, in: looks) }
            VStack(spacing: 8) {
                Text(look?.title ?? "").font(.flexSubheadlineMedium).foregroundStyle(Theme.text)
                HStack(spacing: 6) {
                    ForEach(looks) { item in
                        Capsule().fill(item == look ? Theme.accentText : Theme.border).frame(width: item == look ? 18 : 6, height: 6)
                    }
                }
                .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: look)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityHidden(true) // the picture says it
        }
        .task { await hint() }
    }

    private func next(in looks: [ShareLook]) -> ShareLook? {
        look.flatMap(looks.firstIndex).flatMap { looks.indices.contains($0 + 1) ? looks[$0 + 1] : nil }
    }

    /// Three times, the next look comes in a quarter of the way and springs back.
    private func hint() async {
        let isDemo = LaunchOptions.current.usesDemoData
        guard mayHint, isDemo || timesSwiped < Self.enough, next(in: card.looks) != nil else { return }
        do {
            try await Task.sleep(for: .seconds(0.8)) // the picture comes first
            guard mayHint else { return }
            withAnimation(.easeOut(duration: 0.25)) { showsHint = true }
            if reduceMotion { try await Task.sleep(for: .seconds(4)) }
            for _ in 0..<(reduceMotion ? 0 : 3) {
                try await Task.sleep(for: .seconds(0.45))
                guard mayHint else { break }
                withAnimation(.spring(duration: 0.55, bounce: 0.15)) { peek = 1 }
                try await Task.sleep(for: .seconds(0.75))
                guard mayHint else { break }
                withAnimation(.spring(duration: 0.6, bounce: 0.35)) { peek = 0 }
                try await Task.sleep(for: .seconds(0.55))
            }
            stopHint()
        } catch {} // the screen closed
    }

    private func stopHint() {
        mayHint = false
        withAnimation(.easeOut(duration: 0.2)) { (showsHint, peek) = (false, 0) }
    }

    /// The user's own finger ends the hint. Counted once for each post.
    private func swiped() {
        guard !hasSwiped else { return }
        hasSwiped = true
        if !LaunchOptions.current.usesDemoData { timesSwiped += 1 }
        stopHint()
    }

    private func move(_ step: Int, in looks: [ShareLook]) {
        guard let place = look.flatMap(looks.firstIndex), looks.indices.contains(place + step) else { return }
        look = looks[place + step]
    }
}

private struct SwipeHint: View {
    var body: some View {
        Label("Swipe for more looks", systemImage: "hand.draw.fill")
            .font(.flexSubheadlineMedium)
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(minHeight: 40)
            .background(.black.opacity(0.55), in: .capsule)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// What lies behind every look: the photo, or FLEX's own background.
struct PhotoBack: View {
    let photo: UIImage?

    var body: some View {
        ZStack {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill().frame(width: ShareCanvas.size.width, height: ShareCanvas.size.height).clipped()
                LinearGradient(
                    stops: [.init(color: .black.opacity(0.45), location: 0), .init(color: .clear, location: 0.3), .init(color: .clear, location: 0.5), .init(color: .black.opacity(0.75), location: 1)],
                    startPoint: .top, endPoint: .bottom
                )
            } else {
                Theme.background
                LinearGradient(colors: [.clear, Theme.surfaceRaised], startPoint: .top, endPoint: .bottom)
            }
        }
        .frame(width: ShareCanvas.size.width, height: ShareCanvas.size.height)
        .environment(\.colorScheme, .dark)
    }
}

/// The words and numbers of one look, always at the bottom, away from a face.
struct LookLayer: View {
    let look: ShareLook
    let card: ShareCard
    let unit: WeightUnit
    let hasPhoto: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(look == .name || look == .plain ? "" : card.name).font(.flexSubheadlineMedium).lineLimit(1)
                Spacer(minLength: 0)
                Text("FLEX").font(.custom("InstrumentSerif-Italic", size: 26, relativeTo: .title2))
            }
            Spacer(minLength: 0)
            content
        }
        .foregroundStyle(Theme.text)
        .shadow(color: .black.opacity(hasPhoto ? 0.4 : 0), radius: 4)
        .padding(24)
        .frame(width: ShareCanvas.size.width, height: ShareCanvas.size.height)
        .environment(\.colorScheme, .dark)
        .environment(\.dynamicTypeSize, .large)
    }

    @ViewBuilder
    private var content: some View {
        switch look {
        case .split:
            rows(card.split.prefix(7).map { ($0.id, $0.name, false) })
        case .volume:
            Text("Lifted").font(.flexSubheadlineMedium)
            big("\(card.volume(in: unit).formatted())", unit.rawValue)
        case .place:
            stamp(card.place)
        case .lifts:
            rows(card.lifts.prefix(3).map { ($0.name, $0.text, $0.isRecord) })
        case .sets:
            big("\(card.sets)", card.sets == 1 ? "set" : "sets")
            dots
        case .muscles:
            StoryFigures(pose: card.pose, muscles: card.muscles).padding(.bottom, 12)
            Text(card.muscles.filter { $0.role == .primary }.prefix(4).map(\.muscle.title).formatted(.list(type: .and))).font(.flexSubheadlineMedium).lineLimit(2)
        case .glance:
            HStack(alignment: .top, spacing: 24) {
                fact("\(card.seconds / 60)", "minutes")
                if card.kilograms > 0 { fact(card.volume(in: unit).formatted(), unit.rawValue) }
                fact("\(card.sets)", card.sets == 1 ? "set" : "sets")
            }
        case .plain:
            EmptyView() // FLEX in the corner stays
        case .name:
            let words = card.name.split(separator: " ")
            Text("\(words.dropLast().joined(separator: " ")) \(Text(words.last ?? "").font(.custom("InstrumentSerif-Italic", size: 60, relativeTo: .largeTitle)))")
                .font(.flexSet)
                .lineLimit(3)
                .minimumScaleFactor(0.5)
        }
    }

    private func big(_ number: String, _ unit: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(number).font(.custom("InstrumentSerif-Regular", size: 100, relativeTo: .largeTitle))
            Text(unit).font(.custom("InstrumentSerif-Regular", size: 30, relativeTo: .title))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.4)
    }

    /// The classic location stamp, in FLEX's own type. Faint until the user adds the place.
    private func stamp(_ place: StoryPlace?) -> some View {
        let words = (place.map { $0.name ?? $0.coordinates } ?? "Your gym").split(separator: " ")
        return VStack(alignment: .leading, spacing: 4) {
            Text("\(words.dropLast().joined(separator: " ")) \(Text(words.last ?? "").font(.custom("InstrumentSerif-Italic", size: 38, relativeTo: .largeTitle)))")
                .font(.custom("InstrumentSerif-Regular", size: 38, relativeTo: .largeTitle))
                .lineLimit(2)
                .minimumScaleFactor(0.5)
            if place == nil || place?.name != nil {
                HStack(spacing: 8) {
                    Circle().fill(Theme.accent).frame(width: 7, height: 7)
                    Text(place?.coordinates ?? "00.00° N, 00.00° W").font(.flexSubheadlineMedium.monospacedDigit()).tracking(0.8).lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .overlay { Rectangle().strokeBorder(Theme.text, lineWidth: 1.5) }
        .opacity(place == nil ? 0.45 : 1)
    }

    private var dots: some View {
        let count = card.setDots, all = count.warmUps + count.working
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(16), spacing: 8), count: 11), alignment: .leading, spacing: 8) {
            ForEach(0..<all, id: \.self) { Circle().fill($0 < count.warmUps ? Theme.textSecondary : Theme.accent).frame(width: 16, height: 16) }
        }
    }

    private func fact(_ value: String, _ name: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.flexReps).lineLimit(1).minimumScaleFactor(0.6)
            Text(name).font(.flexFootnote)
        }
    }

    private func rows(_ rows: [(name: String, value: String, isRecord: Bool)]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                Rectangle().fill(.white.opacity(0.25)).frame(height: 1)
                VStack(alignment: .leading, spacing: 0) {
                    Text(row.isRecord ? "\(row.name) · New best" : row.name).font(.flexFootnote).lineLimit(1)
                    Text(row.value)
                        .font(.custom("InstrumentSerif-Regular", size: 28, relativeTo: .title))
                        .foregroundStyle(row.isRecord ? Theme.accent : Theme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, look == .split ? 5 : 8)
            }
        }
    }
}
