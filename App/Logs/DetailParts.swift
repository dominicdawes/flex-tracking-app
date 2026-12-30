import FlexCore
import SwiftUI

/// The top of a workout's page (S57): dot art that fades into the page, a small
/// label, the serif name, then a small muscle map with its muscles in words.
struct DetailHeader: View {
    let pose: Pose
    let label: String
    let title: String
    let muscles: [MuscleUse]
    @Binding var titleBottom: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PoseView(pose: pose, muscles: muscles)
                .frame(height: 340)
                .frame(maxWidth: .infinity)
                .mask {
                    LinearGradient(stops: [.init(color: .black, location: 0.65), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)
                }
                .padding(.bottom, -52)
            VStack(alignment: .leading, spacing: 4) {
                Text(label).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                Text(title)
                    .font(.flexDisplay)
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                    .largeTitle(bottom: $titleBottom)
            }
            if !muscles.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 20) { map }
                    VStack(alignment: .leading, spacing: 12) { map }
                }
            }
        }
    }

    @ViewBuilder
    private var map: some View {
        TinyBodyMap(muscles: muscles, height: 112).accessibilityHidden(true) // the words beside it say the same
        VStack(alignment: .leading, spacing: 8) {
            ForEach(MuscleRole.allCases, id: \.self) { role in
                MuscleText(title: role.title, muscles: muscles.filter { $0.role == role }.map(\.title))
            }
        }
        .frame(minWidth: 140, maxWidth: .infinity, alignment: .leading)
    }
}

/// Large numbers in a row. They stack when the text is large.
struct FactRow: View {
    struct Fact: Hashable { let name: String, value: String }

    let facts: [Fact]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 28) { content }
            VStack(alignment: .leading, spacing: 12) { content }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var content: some View {
        ForEach(facts, id: \.self) { fact in
            VStack(alignment: .leading, spacing: 2) {
                Text(fact.name).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                Text(fact.value).font(.flexReps).foregroundStyle(Theme.text).dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
            .lineLimit(1)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(fact.name)
            .accessibilityValue(fact.value)
        }
    }
}

struct DetailNotes: View {
    let notes: String
    /// What the user wrote about a finished workout. A saved workout has a description.
    var title = "Notes"

    var body: some View {
        if !notes.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                Text(notes).foregroundStyle(Theme.text)
            }
            .card()
        }
    }
}
