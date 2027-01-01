import FlexCore
import SwiftUI

/// A finished workout with every set that was logged (S57).
struct SessionPage: View {
    @Environment(AppModel.self) private var model
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @AppStorage("effortScale") private var scale = EffortScale.rpe
    @State private var page: AppModel.SessionDetails?
    @State private var isMissing = false
    @State private var hasOpenedEditor = false
    @State private var titleBottom: CGFloat = 0
    @State private var edit: SessionEdit?
    @State private var shared: Shared?
    @State private var story: Shared?
    /// The picture that was shared of this workout, and the same one while it is open.
    @State private var kept: KeptStory?
    @State private var opened: KeptStory?
    @State private var asksToDelete = false
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss
    let id: UUID

    private struct Shared: Identifiable { let id = UUID(), card: ShareCard }

    private struct Reload: Equatable { let version: Int, id: UUID }

    var body: some View {
        ScrollView {
            if let page {
                LazyVStack(alignment: .leading, spacing: 24) {
                    DetailHeader(
                        pose: page.session.pose, label: "Finished \(page.session.localDay.text(.long))", title: page.session.name,
                        muscles: page.muscles, titleBottom: $titleBottom
                    )
                    if !page.session.allSets.isEmpty {
                        StoryButton { post(page.session) }.accessibilityHint("Opens the camera")
                    }
                    FactRow(facts: facts(page.session, page.heart?.whole))
                    if let kept { StoryCard(session: id, story: kept) { opened = kept } }
                    if let gym = page.session.gymName { Text("At \(gym)").foregroundStyle(Theme.textSecondary) }
                    DetailNotes(notes: page.session.notes)
                    ForEach(page.session.blocks) { block in
                        ForEach(block.exercises.filter { !$0.sets.isEmpty }) { exercise in
                            LoggedExercise(exercise: exercise, block: block.type, scale: scale, heart: page.heart?.sets ?? [:])
                        }
                    }
                }
                .padding(16)
                .headerPage()
            } else if isMissing {
                Text("This workout could not be found.").foregroundStyle(Theme.textSecondary).padding(16)
            }
        }
        .collapsingHeader(page?.session.name ?? "Workout", below: titleBottom)
        .tabBarRoom()
        .background(ScreenBackground())
        .navigationTitle("Workout")
        .toolbar {
            if let page {
                if !page.session.allSets.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Button { share(page.session) } label: { Image(systemName: "square.and.arrow.up") }.accessibilityLabel("Share workout")
                    }
                }
                ToolbarItem(placement: .primaryAction) { Button("Edit") { edit = SessionEdit(page.session) } }
                ToolbarItem(placement: .secondaryAction) {
                    Button("Delete workout", systemImage: "trash", role: .destructive) { asksToDelete = true }
                }
            }
        }
        .confirmationDialog("Delete this workout from your history?", isPresented: $asksToDelete, titleVisibility: .visible) {
            Button("Delete workout", role: .destructive, action: delete)
        } message: {
            Text("Your totals and records change with it. You cannot undo this. A copy in Apple Health stays there.")
        }
        .sheet(item: $edit) { SessionEditor(edit: $0) }
        .sheet(item: $shared) { ShareView(card: $0.card) }
        .fullScreenCover(item: $story) { StoryFlow(card: $0.card, closesWithCamera: true) }
        .fullScreenCover(item: $opened) { StoryPage(story: $0) }
        .errorAlert($error)
        .task(id: model.storyVersion) {
            let isFirst = kept == nil
            kept = await model.story(id)
            if isFirst, LaunchOptions.current.detail == .story { opened = kept }
        }
        .task(id: Reload(version: model.historyVersion, id: id)) {
            page = await model.sessionDetails(id)
            isMissing = page == nil
            if let detail = LaunchOptions.current.detail, [.editSession, .share, .sharePlace, .shareMuscles, .shareStickers, .storyCamera].contains(detail), !hasOpenedEditor, let page {
                hasOpenedEditor = true
                switch detail {
                case .editSession: edit = SessionEdit(page.session)
                case .storyCamera: post(page.session)
                default: share(page.session)
                }
            }
        }
    }

    private func share(_ session: Session) {
        Task { shared = Shared(card: await model.shareCard(session)) }
    }

    /// Straight to the camera. Closing it comes back here.
    private func post(_ session: Session) {
        Task { story = Shared(card: await model.shareCard(session)) }
    }

    private func delete() {
        do {
            try model.deleteSession(id)
            dismiss()
        } catch { self.error = error.localizedDescription }
    }

    private func facts(_ session: Session, _ heart: HeartRange?) -> [FactRow.Fact] {
        let kilograms = session.workingSets.reduce(0) { $0 + $1.volume }
        let volume = Weight(hundredths: Int((kilograms * 100).rounded()), unit: .kg).converted(to: unit).hundredths / 100
        var facts = [
            FactRow.Fact(name: "Time", value: clockText(Int(session.activeSeconds ?? 0))),
            FactRow.Fact(name: "Sets", value: "\(session.allSets.count)"),
        ]
        if volume > 0 { facts.append(FactRow.Fact(name: "Volume", value: "\(volume.formatted()) \(unit.rawValue)")) }
        if let rpe = session.rpe, scale != .hidden { facts.append(FactRow.Fact(name: "Effort", value: EffortScale.rpe.text(rpe))) }
        if let heart { facts.append(FactRow.Fact(name: "Heart rate", value: "\(heart.average) bpm")) }
        return facts
    }
}

private struct LoggedExercise: View {
    let exercise: SessionExercise
    let block: BlockType
    let scale: EffortScale
    let heart: [UUID: HeartRange]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(exercise.name).font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                Text([block.title, exercise.equipmentName].compactMap(\.self).joined(separator: " · "))
                    .font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            }
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: 2) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            number(row)
                            Text(row.set.text).foregroundStyle(Theme.text)
                            Spacer(minLength: 8)
                            effort(row.set)
                        }
                        .lineLimit(1)
                        VStack(alignment: .leading, spacing: 2) {
                            number(row)
                            Text(row.set.text).foregroundStyle(Theme.text)
                            effort(row.set)
                        }
                    }
                    .monospacedDigit()
                    if let range = heart[row.id] {
                        Text("\(range.average) bpm, up to \(range.highest)").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                    }
                    if !row.set.note.isEmpty { Text(row.set.note).font(.flexFootnote).foregroundStyle(Theme.textSecondary) }
                }
                .accessibilityElement(children: .combine)
            }
            if !exercise.note.isEmpty { Text(exercise.note).font(.flexSubheadline).foregroundStyle(Theme.textSecondary) }
        }
        .card()
    }

    private struct Row: Identifiable {
        let set: SetLog
        /// "1", or the kind of set when it is not a working set.
        let title: String
        var id: UUID { self.set.id }
    }

    private var rows: [Row] {
        var count = 0
        return exercise.sets.map { set in
            if set.type == .working { count += 1 }
            return Row(set: set, title: set.type == .working ? "\(count)" : set.type.title)
        }
    }

    private func number(_ row: Row) -> some View {
        Text(row.title)
            .foregroundStyle(Theme.textSecondary)
            .frame(minWidth: 20, alignment: .leading)
            .accessibilityLabel(row.set.type == .working ? "Set \(row.title)" : row.title)
    }

    @ViewBuilder
    private func effort(_ set: SetLog) -> some View {
        if let rpe = set.rpe, scale != .hidden { Text(scale.text(rpe)).font(.flexSubheadline).foregroundStyle(Effort.color(rpe)) }
    }
}
