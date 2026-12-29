import Foundation

/// One planned session on another day (S30). The weekly plan itself stays the same.
public struct PlanMove: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var workoutId: UUID
    /// The day the plan has it on.
    public var from: LocalDay
    public var to: LocalDay

    public init(id: UUID = UUID(), workoutId: UUID, from: LocalDay, to: LocalDay) {
        self.id = id
        self.workoutId = workoutId
        self.from = from
        self.to = to
    }
}

extension [PlanMove] {
    /// Moves what shows on one day to another. A session that was moved before
    /// keeps its own day in the plan, and going back there ends the move.
    public func moving(_ workoutId: UUID, from: LocalDay, to: LocalDay) -> [PlanMove] {
        guard from != to else { return self }
        var moves = self
        if let index = moves.lastIndex(where: { $0.workoutId == workoutId && $0.to == from }) {
            if moves[index].from == to { moves.remove(at: index) } else { moves[index].to = to }
        } else {
            moves.append(PlanMove(workoutId: workoutId, from: from, to: to))
        }
        return moves
    }

    /// Puts one week back to the plan.
    public func resetting(week first: LocalDay) -> [PlanMove] {
        filter { !($0.from >= first && $0.from < first + 7) && !($0.to >= first && $0.to < first + 7) }
    }
}

// MARK: Rotation (S31)

extension Routine {
    /// A, B, C, A, with no weekdays.
    public var isRotation: Bool { rotation != nil }

    /// The next workout not done, after these finished ones, oldest first. A
    /// workout done out of turn carries on from there.
    public func nextInRotation(after done: [UUID]) -> UUID? {
        let order = days.compactMap(\.workoutId)
        guard !order.isEmpty else { return nil }
        var place = 0
        for id in done {
            for step in 0..<order.count where order[(place + step) % order.count] == id {
                place = (place + step + 1) % order.count
                break
            }
        }
        return order[place]
    }
}
