import FlexCore
import SwiftUI

/// Gym language in plain words (S68).
struct DictionaryPage: View {
    @State private var group = LaunchOptions.current.detail == .dictionaryTempo ? GymTerm.Group.tempo : .foundational
    @State private var term: GymTerm?
    @State private var titleBottom: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Dictionary").font(.flexDisplay).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader).largeTitle(bottom: $titleBottom)
                    Text("Gym words, explained.").foregroundStyle(Theme.textSecondary)
                }
                groups
                Text(group.about).foregroundStyle(Theme.textSecondary)
                if group == .tempo { TempoCard() }
                terms
            }
            .padding(16)
            .headerPage()
        }
        .collapsingHeader("Dictionary", below: titleBottom)
        .tabBarRoom()
        .background(ScreenBackground())
        .navigationTitle("Dictionary")
        .sheet(item: $term) { TermSheet(term: $0) }
        .onAppear { if LaunchOptions.current.detail == .dictionaryTerm, term == nil { term = .term(for: .superset) } }
    }

    private var groups: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(GymTerm.Group.allCases, id: \.self) { choice in
                    Button { group = choice } label: { FilterChip(title: choice.title, isOn: group == choice) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(group == choice ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -16) // the chips slide out at the edge of the screen
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .sensoryFeedback(.selection, trigger: group)
    }

    private var terms: some View {
        let terms = GymTerm.terms(in: group)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(terms) { item in
                Button { term = item } label: { TermRow(term: item) }.buttonStyle(.plain)
                if item != terms.last { Divider().overlay(Theme.border).padding(.leading, 60) }
            }
        }
        .padding(.vertical, -8) // the rows have their own
        .card()
    }
}

private struct TermRow: View {
    let term: GymTerm

    var body: some View {
        HStack(spacing: 12) {
            Text(term.short)
                .font(.flexFootnote.weight(.semibold))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .padding(4)
                .frame(width: 48, height: 48)
                .background(Theme.surfaceRaised, in: .rect(cornerRadius: 10))
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(term.name).font(.flexHeadline)
                Text(term.summary).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
        }
        .foregroundStyle(Theme.text)
        .padding(.vertical, 12)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Four numbers and what each one stands for.
private struct TempoCard: View {
    private static let parts: [(number: String, symbol: String, name: String, word: String)] = [
        ("3", "arrow.down", "Lower", "eccentric"), ("1", "minus", "Pause", "stretched"),
        ("1", "arrow.up", "Lift", "concentric"), ("0", "minus", "Pause", "squeezed"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 0) {
                    ForEach(0..<4) { index in
                        part(index).frame(maxWidth: .infinity)
                        if index < 3 { Theme.border.frame(width: 1, height: 72) }
                    }
                }
                VStack(spacing: 16) { ForEach(0..<4) { part($0).frame(maxWidth: .infinity) } }
            }
            .card()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("An example, 3, 1, 1, 0: lower, pause, lift, pause")
            Text("\(Text("3/1/1/0").font(.flexHeadline)) is 3 seconds down, 1 second at the bottom, 1 second up, and no wait at the top.").foregroundStyle(Theme.text)
            Text("The first number is always the way down, also when the lift starts with the way up. An X means as fast as you can.")
                .font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
        }
    }

    private func part(_ index: Int) -> some View {
        let part = Self.parts[index]
        return VStack(spacing: 4) {
            Text(part.number).font(.flexReps).foregroundStyle(Theme.text)
            HStack(spacing: 4) {
                Image(systemName: part.symbol).font(.caption)
                Text(part.name).font(.flexSubheadlineMedium)
            }
            .foregroundStyle(Theme.text)
            Text(part.word).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
        }
        .lineLimit(1)
        .fixedSize()
    }
}

/// One word, on a sheet as high as its text.
struct TermSheet: View {
    let term: GymTerm
    @State private var height: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(spacing: 2) {
                    Text(term.name).font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                    Text(term.group.title).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                Text(term.details).foregroundStyle(Theme.text)
                ForEach(term.points, id: \.self) { point in
                    HStack(spacing: 14) {
                        Image(systemName: point.symbol)
                            .foregroundStyle(Theme.accentText)
                            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                            .frame(width: 44, height: 44)
                            .background(Theme.surfaceRaised, in: .rect(cornerRadius: 10))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(point.title).font(.flexHeadline).foregroundStyle(Theme.text)
                            Text(point.text).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 20)
            .padding(.top, 32)
            .padding(.bottom, 16)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .flexStyle()
        .presentationDetents(height > 0 ? [.height(height), .large] : [.medium])
        .presentationDragIndicator(.visible)
    }
}

/// The round "i" beside a kind of block. It explains the word on a sheet.
struct ExplainButton: View {
    let block: BlockType
    @State private var term: GymTerm?

    var body: some View {
        Button { term = .term(for: block) } label: {
            Image(systemName: "info.circle").foregroundStyle(Theme.textSecondary).frame(width: 44, height: 44).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.vertical, -12) // a large place to tap, without a higher row
        .accessibilityLabel("What is \(block.title)?")
        .sheet(item: $term) { TermSheet(term: $0) }
    }
}

/// The small book that opens the dictionary. Only inside the Workouts tab.
struct DictionaryLink: View {
    var body: some View {
        NavigationLink(value: WorkoutsView.Route.dictionary) {
            Image(systemName: "character.book.closed").foregroundStyle(Theme.textSecondary).frame(width: 44, height: 44, alignment: .trailing).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Dictionary")
    }
}

/// A gray line of text that says which part of a page starts here.
struct PartLabel: View {
    let text: String

    var body: some View {
        Text(text).font(.flexHeadline).foregroundStyle(Theme.textSecondary).accessibilityAddTraits(.isHeader)
    }
}
