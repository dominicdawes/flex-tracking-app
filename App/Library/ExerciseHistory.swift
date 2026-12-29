import FlexCore
import SwiftUI

extension AppModel {
    func exerciseHistory(_ id: UUID, skip: Int, limit: Int) async -> [ExerciseVisit] {
        let store = store
        return await Task.detached { (try? store.exerciseHistory(id, skip: skip, limit: limit)) ?? [] }.value
    }
}

/// Every workout with this exercise, newest first (N4).
struct ExerciseHistory: View {
    private static let page = 5

    @Environment(AppModel.self) private var model
    @State private var visits: [ExerciseVisit] = []
    @State private var hasMore = false
    @State private var isLoading = false
    @State private var opened: OpenedSession?
    let exerciseId: UUID

    private struct Reload: Equatable { let version: Int, id: UUID }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            if !visits.isEmpty { Text("History").font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader) }
            ForEach(visits) { visit in
                Button { opened = OpenedSession(id: visit.id) } label: { row(visit) }.buttonStyle(.plain)
            }
            if hasMore {
                Button("Show more", action: more).foregroundStyle(Theme.accentText).frame(minHeight: 44).buttonStyle(.plain).disabled(isLoading)
            }
        }
        .modifier(CardIfFilled(isFilled: !visits.isEmpty))
        .task(id: Reload(version: model.historyVersion, id: exerciseId)) {
            let count = max(visits.count, Self.page), loaded = await model.exerciseHistory(exerciseId, skip: 0, limit: count + 1)
            guard !Task.isCancelled else { return }
            visits = Array(loaded.prefix(count))
            hasMore = loaded.count > count
        }
        .sheet(item: $opened) { SessionSheet(id: $0.id) }
    }

    private func more() {
        isLoading = true
        let shown = visits.count
        Task {
            let loaded = await model.exerciseHistory(exerciseId, skip: shown, limit: 21)
            isLoading = false
            guard visits.count == shown else { return }
            visits += loaded.prefix(20)
            hasMore = loaded.count > 20
        }
    }

    private func row(_ visit: ExerciseVisit) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(visit.day.text(.long)).font(.flexSubheadlineMedium).foregroundStyle(Theme.text)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.flexFootnote).foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
            }
            Text(visit.name).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            Text(visit.sets.map(\.text).joined(separator: ", ")).font(.flexSubheadline).foregroundStyle(Theme.text).multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

private struct CardIfFilled: ViewModifier {
    let isFilled: Bool

    func body(content: Content) -> some View { if isFilled { content.card() } else { content } }
}
