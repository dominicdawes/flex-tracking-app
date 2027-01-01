import ActivityKit
import AppIntents
import FlexCore
import Foundation

/// The running workout on the Lock Screen and in the Dynamic Island (S5).
struct WorkoutActivity: ActivityAttributes {
    typealias ContentState = LiveCard

    let sessionId: UUID
}

/// Where the Lock Screen buttons end up. iOS runs them inside FLEX, which it
/// starts in the background if it has to. `FLEXApp` sets the handler first.
@MainActor
enum LiveButtons {
    static var handle: (@MainActor (LiveCommand) async -> Void)?

    static func press(_ id: String, _ command: @Sendable (UUID) -> LiveCommand) async {
        guard let id = UUID(uuidString: id) else { return }
        await handle?(command(id))
    }
}

struct LogSetIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Log set"
    static let isDiscoverable = false
    @Parameter(title: "Set") var setId: String

    init() {}
    init(_ id: UUID) { setId = id.uuidString }

    func perform() async throws -> some IntentResult {
        await LiveButtons.press(setId) { .log(setId: $0) }
        return .result()
    }
}

struct SkipRestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Skip rest"
    static let isDiscoverable = false
    @Parameter(title: "Set") var setId: String

    init() {}
    init(_ id: UUID) { setId = id.uuidString }

    func perform() async throws -> some IntentResult {
        await LiveButtons.press(setId) { .skipRest(setId: $0) }
        return .result()
    }
}

struct NextExerciseIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Next exercise"
    static let isDiscoverable = false
    @Parameter(title: "Set") var setId: String

    init() {}
    init(_ id: UUID) { setId = id.uuidString }

    func perform() async throws -> some IntentResult {
        await LiveButtons.press(setId) { .nextExercise(from: $0) }
        return .result()
    }
}

/// One mark or more on the weight ruler. Live Activities take taps, and no dragging.
struct TurnWeightIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Change weight"
    static let isDiscoverable = false
    @Parameter(title: "Set") var setId: String
    @Parameter(title: "Steps") var steps: Int

    init() {}
    init(_ id: UUID, by steps: Int) { (setId, self.steps) = (id.uuidString, steps) }

    func perform() async throws -> some IntentResult {
        let steps = steps
        await LiveButtons.press(setId) { .turn(setId: $0, by: steps) }
        return .result()
    }
}

struct AddRestIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Change rest"
    static let isDiscoverable = false
    @Parameter(title: "Set") var setId: String
    @Parameter(title: "Seconds") var seconds: Int

    init() {}
    init(_ id: UUID, seconds: Int) { (setId, self.seconds) = (id.uuidString, seconds) }

    func perform() async throws -> some IntentResult {
        let seconds = seconds
        await LiveButtons.press(setId) { .addRest(setId: $0, seconds: seconds) }
        return .result()
    }
}

struct AddRepsIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Change reps"
    static let isDiscoverable = false
    @Parameter(title: "Set") var setId: String
    @Parameter(title: "Steps") var steps: Int

    init() {}
    init(_ id: UUID, by steps: Int) { (setId, self.steps) = (id.uuidString, steps) }

    func perform() async throws -> some IntentResult {
        let steps = steps
        await LiveButtons.press(setId) { .addAmount(setId: $0, steps: steps) }
        return .result()
    }
}
