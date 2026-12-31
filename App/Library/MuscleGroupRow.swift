import FlexCore
import SwiftUI

/// Areas of the body to swipe through, each with a small map (S59).
struct MuscleGroupRow: View {
    let exercise: Exercise
    let opened: MuscleGroup?
    let onTap: (MuscleGroup) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { row in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(MuscleGroup.allCases, id: \.self) { group in
                        MuscleGroupCard(group: group, summary: exercise.summary(of: group), isOpen: group == opened) { onTap(group) }
                            .id(group)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 2) // room for the outline
                .fixedSize(horizontal: false, vertical: true)
            }
            .scrollIndicators(.hidden)
            .onChange(of: opened, initial: true) { old, new in
                guard let new else { return }
                withAnimation(reduceMotion || old == new ? nil : .default) { row.scrollTo(new, anchor: .center) }
            }
        }
    }
}

/// The same cards above the exercise library. A tap shows only the exercises for that area.
struct MuscleGroupFilter: View {
    @Binding var picked: MuscleGroup?

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(MuscleGroup.allCases, id: \.self) { group in
                    MuscleGroupCard(group: group, summary: nil, isOpen: group == picked, isFilter: true) { picked = picked == group ? nil : group }
                }
            }
            .padding(.vertical, 2) // room for the outline
            .fixedSize(horizontal: false, vertical: true)
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }
}

private struct MuscleGroupCard: View {
    let group: MuscleGroup
    let summary: String?
    let isOpen: Bool
    var isFilter = false
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                MuscleGroupMap(group: group).equatable().frame(width: 92, height: 62)
                ZStack {
                    if !isFilter { names(" ").hidden() } // room for the second line, so a pick never moves the muscles below
                    names(summary)
                }
                .fixedSize()
                .frame(maxHeight: .infinity)
            }
            .foregroundStyle(Theme.text)
            .padding(6)
            .frame(minWidth: 104, minHeight: isFilter ? 92 : 108, maxHeight: .infinity)
            .background(isOpen ? Theme.surfaceSelected : Theme.surfaceRaised, in: .rect(cornerRadius: 14))
            .overlay { if isOpen { RoundedRectangle(cornerRadius: 14).stroke(Theme.accentText, lineWidth: 1.5) } }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // "Chest" alone is the muscle's own button below.
        .accessibilityLabel("\(group.title) group")
        .accessibilityValue(isFilter ? "" : summary ?? "None picked")
        .accessibilityHint(isFilter ? (isOpen ? "Shows all exercises" : "Shows only its exercises") : isOpen ? "Hides its muscles" : "Shows its muscles")
        .accessibilityAddTraits(isOpen ? .isSelected : [])
    }

    private func names(_ summary: String?) -> some View {
        VStack(spacing: 0) {
            Text(group.title).font(.flexFootnote.weight(.medium))
            if let summary { Text(summary).font(.flexCaption).foregroundStyle(Theme.accentText) }
        }
    }
}

/// A close-up of the muscle map. It redraws only for another group, body or appearance.
private struct MuscleGroupMap: View, Equatable {
    let group: MuscleGroup
    @Environment(\.bodySex) private var sex

    nonisolated static func == (one: Self, other: Self) -> Bool { one.group == other.group }

    var body: some View {
        Canvas { context, size in
            guard let figure = DotFigure.standing(group.side, sex), let frame = group.frame(sex, aspect: size.width / size.height) else { return }
            let scale = size.height / frame.height
            context.translateBy(x: -frame.x * scale, y: -frame.y * scale)
            let muscles = group.mapMuscles.map { MuscleUse($0, .primary) }
            DotPaths(figure, in: frame, muscles: muscles, scale: scale, isOnDark: context.environment.colorScheme == .dark, isBold: true)
                .fill(context) { $0 == nil ? Theme.muscleSkin : Theme.musclePrimary }
        }
        .accessibilityHidden(true)
    }
}
