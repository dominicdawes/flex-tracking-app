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
