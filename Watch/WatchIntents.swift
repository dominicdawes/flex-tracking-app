import AppIntents
import FlexCore

// The Action button of an Apple Watch Ultra. The user picks FLEX for it once in
// the Watch's Settings > Action Button > Workout. The first press starts today's
// workout. Each press after that does what the big button on the screen does.

enum ActionWorkout: String, AppEnum {
    case today

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Workout"
    static let caseDisplayRepresentations: [ActionWorkout: DisplayRepresentation] = [
        .today: DisplayRepresentation(title: "Today's workout", subtitle: "Then start and finish each round"),
    ]
}

struct StartTodayIntent: StartWorkoutIntent {
    static let title: LocalizedStringResource = "Start today's workout"
    static let openAppWhenRun = true
    static var suggestedWorkouts: [StartTodayIntent] { [StartTodayIntent()] }

    @Parameter(title: "Workout") var workoutStyle: ActionWorkout

    init() { workoutStyle = .today }

    var displayRepresentation: DisplayRepresentation {
        ActionWorkout.caseDisplayRepresentations[workoutStyle] ?? "Today's workout"
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        await WatchModel.ready()?.startToday()
        return .result(actionButtonIntent: NextStepIntent())
    }
}

/// Starts or finishes a sprint, marks a set done, or ends the rest.
struct NextStepIntent: AppIntent {
    static let title: LocalizedStringResource = "Next step of the workout"
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        // Not during "3, 2, 1", where a second press would finish the first set.
        if let model = await WatchModel.ready(), model.startCount == nil { model.live?.mainAction() }
        return .result(actionButtonIntent: NextStepIntent())
    }
}

/// The Action button and the side button together.
struct PauseIntent: PauseWorkoutIntent {
    static let title: LocalizedStringResource = "Pause workout"

    @MainActor
    func perform() async throws -> some IntentResult {
        if let live = await WatchModel.ready()?.live, !live.isPaused { live.togglePause() }
        return .result()
    }
}

struct ResumeIntent: ResumeWorkoutIntent {
    static let title: LocalizedStringResource = "Resume workout"

    @MainActor
    func perform() async throws -> some IntentResult {
        if let live = await WatchModel.ready()?.live, live.isPaused { live.togglePause() }
        return .result()
    }
}

extension WatchModel {
    /// FLEX may still be opening when the button is pressed.
    static func ready() async -> WatchModel? {
        for _ in 0..<50 where current == nil { try? await Task.sleep(for: .milliseconds(200)) }
        return current
    }

    /// With a workout running, the button does its next step instead.
    func startToday() async {
        if let live { return live.mainAction() }
        guard let next = plan.week.plans(on: plan.today).first(where: { !plan.doneToday.contains($0.id) }) else { return }
        await start(next.id)
    }

    private static let hintKey = "actionButtonHintShown"

    /// Tells watchOS what the button does while a workout runs. Only once, because
    /// watchOS may answer with a hint over the workout. Without it, a press starts
    /// "today's workout", which is the next step while one runs. Returns whether it did.
    func setsActionButton() -> Bool {
        guard !LaunchOptions.current.usesDemoData, !UserDefaults.standard.bool(forKey: Self.hintKey) else { return false }
        UserDefaults.standard.set(true, forKey: Self.hintKey)
        Task { _ = try? await NextStepIntent().donate() }
        return true
    }
}
