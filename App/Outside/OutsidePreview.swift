#if DEBUG
import FlexCore
import SwiftUI

/// The widgets and the Lock Screen card on one page, for screenshots only.
/// The simulator cannot be asked to put them on its own Home Screen.
struct OutsidePreview: View {
    @Environment(AppModel.self) private var model
    @State private var grid: GridSnapshot?
    private let cards = Sample.cards

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                HStack(spacing: 12) { ForEach(Sample.streaks, id: \.self) { streak($0) } }
                ForEach(cards) { sample in
                    LiveCardView(card: sample.card, isStale: sample.isStale).background(Theme.background, in: .rect(cornerRadius: 24))
                }
                if let grid {
                    let today = LocalDay(.now, in: .current)
                    WeekWidgetView(snapshot: grid, today: today).padding(16).frame(width: 158, height: 158)
                        .background(Theme.surface, in: .rect(cornerRadius: 24))
                    GridWidgetView(snapshot: grid, today: today).padding(16).frame(width: 338, height: 158)
                        .background(Theme.surface, in: .rect(cornerRadius: 24))
                }
            }
            .padding(12)
        }
        .background(Theme.surfaceSelected)
        .task { grid = await model.gridSnapshot() }
    }

    /// Finished sessions this week: a safe streak, then one in danger.
    private func streak(_ sessions: Int) -> some View {
        let last = LocalDay(.now, in: .current).weekStart(firstWeekday: 1) + 6
        let days = (1...3).flatMap { week in (0..<3).map { last - week * 7 - $0 } } + (0..<sessions).map { last - 4 - $0 }
        return StreakWidgetView(streak: Streak(sessionDays: days, goals: [], planned: 3, start: .sunday, today: last), today: last)
            .padding(16).frame(width: 158, height: 158).background(Theme.surface, in: .rect(cornerRadius: 24))
    }

    private struct Sample: Identifiable {
        static let streaks = [3, 2]
        let id: Int
        let card: LiveCard
        var isStale = false

        @MainActor static let cards: [Sample] = {
            let start = Date.now - 1_122
            let sets = (0..<4).map { _ in SetTarget(reps: 8) }
            let lifts = LiveWorkout(Session(name: "Push and pull", start: start, blocks: [
                SessionBlock(restSeconds: 90, exercises: [SessionExercise(name: "Seated Cable Rows", targets: sets)]),
                SessionBlock(restSeconds: 90, exercises: [SessionExercise(name: "Push-Ups", targets: [SetTarget(reps: 12)])]),
            ]))
            func card(_ workout: LiveWorkout, _ place: Int) -> LiveCard {
                let next = LiveCard.NextSet(id: sets[place].id, exercise: "Seated Cable Rows", place: "Set \(place + 1) of 4", weight: "185 lb", amount: "8 reps", dial: WeightWindow(LoadSetup(kind: .barbell, unit: .lb), now: 18_500), steps: (0..<4).map { $0 < place }, step: place)
                return LiveCard(workout, next: next, logged: "Set 1") { $0.kind == .work ? "Mountain Climbers" : $0.kind.title }
            }
            let done = lifts.finished(sets[0].id, entry: SetEntry(reps: 8), at: .now - 22).map { log in var next = lifts; next.apply(log); return next } ?? lifts
            var resting = done
            resting.state.rest = RestTimer(after: sets[0].id, seconds: 90, at: .now - 22)
            var over = lifts
            over.state.rest = RestTimer(after: sets[0].id, seconds: 90, at: .now - 90)
            var paused = resting
            paused.pause(at: .now)
            var counting = done
            counting.state.rest = RestTimer(after: sets[0].id, seconds: nil, at: .now - 72)
            var change = card(resting, 1)
            change.nextExercise = "Incline Dumbbell Bench Press"
            var plates = card(done, 1)
            var bodyweight = plates
            plates.next?.dial = nil
            bodyweight.next?.dial = nil
            bodyweight.next?.weight = nil
            bodyweight.next?.exercise = "Push-Ups"
            var random = SystemRandomNumberGenerator()
            let block = SessionBlock(type: .circuit, rounds: 3, workSeconds: 40, restSeconds: 20, exercises: [SessionExercise(name: "Mountain Climbers", targets: (0..<3).map { _ in SetTarget(seconds: 40) })])
            var circuit = LiveWorkout(Session(name: "Engine circuit", start: start, blocks: [block]))
            circuit.state.run = block.run(at: .now - 5, using: &random)
            return [
                Sample(id: 0, card: card(done, 1)), Sample(id: 7, card: plates), Sample(id: 8, card: bodyweight), Sample(id: 2, card: card(over, 1), isStale: true),
                Sample(id: 1, card: card(resting, 1)),
                Sample(id: 5, card: card(counting, 1)), Sample(id: 6, card: change),
                Sample(id: 3, card: card(paused, 1)), Sample(id: 4, card: card(circuit, 0)),
            ]
        }()
    }
}
#endif
