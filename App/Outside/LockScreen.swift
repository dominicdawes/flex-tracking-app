import ActivityKit
import FlexCore
import UIKit

/// Shows the running workout outside FLEX. Demo data shows nothing there.
@MainActor
protocol LockScreen {
    /// Nil takes it away.
    func show(_ card: LiveCard?, of sessionId: UUID?)
    /// FLEX is on screen again, which is the only time iOS lets a new one start.
    func refresh()
    /// Waits until what was shown last has reached iOS.
    func settled() async
}

struct NoLockScreen: LockScreen {
    func show(_ card: LiveCard?, of sessionId: UUID?) {}
    func refresh() {}
    func settled() async {}
}

/// Apple's Live Activity (S5).
@MainActor
final class LiveActivityScreen: LockScreen {
    private struct Wanted: Equatable, Sendable {
        let sessionId: UUID
        let card: LiveCard
    }

    private var wanted: Wanted?
    /// The workout that already has one. If the user closes it, it stays closed.
    private var started: UUID?
    private var work: Task<Void, Never>?

    func show(_ card: LiveCard?, of sessionId: UUID?) {
        let next = card.flatMap { card in sessionId.map { Wanted(sessionId: $0, card: card) } }
        guard next == nil || next != wanted else { return }
        wanted = next
        refresh()
    }

    func refresh() {
        let earlier = work
        // One at a time, so an old card never replaces a new one.
        work = Task { [weak self] in
            await earlier?.value
            guard let self else { return }
            let wanted = wanted
            let canStart = UIApplication.shared.applicationState != .background && wanted?.sessionId != started
            if await Self.bringUpToDate(wanted, canStart: canStart) { started = wanted?.sessionId }
        }
    }

    func settled() async { await work?.value }

    /// Returns whether the workout is on the Lock Screen.
    private nonisolated static func bringUpToDate(_ wanted: Wanted?, canStart: Bool) async -> Bool {
        var isShown = false
        for activity in Activity<WorkoutActivity>.activities {
            guard let wanted, activity.attributes.sessionId == wanted.sessionId, !isShown else {
                await activity.end(nil, dismissalPolicy: .immediate)
                continue
            }
            isShown = true
            await activity.update(content(wanted))
        }
        guard let wanted, !isShown, canStart, ActivityAuthorizationInfo().areActivitiesEnabled else { return isShown }
        return (try? Activity.request(attributes: WorkoutActivity(sessionId: wanted.sessionId), content: content(wanted))) != nil
    }

    private nonisolated static func content(_ wanted: Wanted) -> ActivityContent<LiveCard> {
        ActivityContent(state: wanted.card, staleDate: wanted.card.changesAt)
    }
}

extension LiveModel {
    var card: LiveCard { LiveCard(workout, next: nextSet, logged: restedSet, name: name(of:)) }

    /// "Set 2", the set that the rest follows.
    private var restedSet: String? {
        guard let id = workout.state.rest?.setId, let exercise = workout.exercise(ofSet: id) else { return nil }
        return LiveSet.all(of: exercise, in: self).first { $0.id == id }?.name
    }

    private var nextSet: LiveCard.NextSet? {
        guard let id = workout.state.currentSetId, !workout.isDone(id), let exercise = workout.exercise(ofSet: id) else { return nil }
        let sets = LiveSet.all(of: exercise, in: self)
        guard let set = sets.first(where: { $0.id == id }) else { return nil }
        let place = set.entry.type == .working ? "\(set.name) of \(sets.count { $0.entry.type == .working })" : set.name
        let hasDial = !set.setup.usesPlates && (set.setup.kind != .bodyweight || set.entry.load != nil)
        let dial = hasDial ? WeightWindow(set.setup, now: set.entry.load?.selected.converted(to: set.setup.unit).hundredths ?? 0) : nil
        let alike = sets.filter { ($0.entry.type == .warmUp) == (set.entry.type == .warmUp) }
        return LiveCard.NextSet(
            id: id, exercise: exercise.name, place: place, weight: set.weight, amount: set.amount, dial: dial,
            steps: alike.map { workout.isDone($0.id) }, step: alike.firstIndex { $0.id == id }
        )
    }
}
