import Foundation

/// Debug launch arguments used to open one screen for a screenshot:
/// `-FLEXDemo YES -FLEXScreen logs`.
public struct LaunchOptions: Equatable, Sendable {
    /// Load fixed sample data into a temporary database.
    public var usesDemoData = false
    /// Keeps the sample data in a file, so a test can force-quit FLEX and reopen
    /// it: `-FLEXDemo NEW`, then `-FLEXDemo KEEP`.
    public var demoFile: DemoFile?
    /// Whether the iPhone and the Watch talk to each other. Demo data only does
    /// when a test asks for it: `-FLEXSync YES`.
    public var syncs = true
    /// Whether FLEX puts anything on the Lock Screen and Home Screen. Demo data
    /// only does when a test asks for it: `-FLEXOutside YES`.
    public var showsOutside = true
    /// The screen to open, or nil for the normal first screen.
    public var screen: String?
    /// Show the welcome flow from its first step, for UI tests: `-FLEXWelcome restart`.
    public var restartsWelcome = false

    /// Whether FLEX opens with its logo and name. Demo data goes straight to its screen,
    /// unless a test asks: `-FLEXIntro YES`.
    public var showsIntro = true
    /// Holds the last moment of it, for a screenshot.
    public var holdsIntro: Bool { detail == .launch }

    public init() {}

    public init(arguments: [String]) {
        let demo = Self.value(after: "-FLEXDemo", in: arguments)?.uppercased()
        demoFile = demo.flatMap(DemoFile.init)
        usesDemoData = demo == "YES" || demoFile != nil
        syncs = !usesDemoData || Self.value(after: "-FLEXSync", in: arguments) == "YES"
        showsOutside = !usesDemoData || Self.value(after: "-FLEXOutside", in: arguments) == "YES"
        screen = Self.value(after: "-FLEXScreen", in: arguments)
        restartsWelcome = Self.value(after: "-FLEXWelcome", in: arguments) == "restart"
        showsIntro = !usesDemoData && screen == nil && !restartsWelcome || Self.value(after: "-FLEXIntro", in: arguments) == "YES" || detail == .launch
    }

    /// The tab to open first. An unknown name falls back to Dash.
    public var initialTab: AppTab {
        if let detail, [.session, .story, .editSession, .share, .sharePlace, .shareMuscles, .shareStickers, .storyCamera, .logsMonth, .searchNotes].contains(detail) { return .logs }
        if detail == .musicApps { return .music }
        if detail == .quickIntervals || detail == .quickSprints { return .start }
        if let detail, [.startMenu, .streakWin, .greeting, .streak, .muscles, .musclesFemale, .trainingLoad, .loadWarning, .loadAdvice, .bodyWeight, .weightGoal, .lifts, .strengthBalance].contains(detail) { return .dash }
        if detail != nil { return .workouts }
        return screen.flatMap(AppTab.init(rawValue:)) ?? .dash
    }

    /// The screen to open on top of the first tab, if any.
    public var detail: DetailScreen? {
        screen.flatMap(DetailScreen.init(rawValue:))
    }

    /// The Watch screen to open, for the Watch app.
    public var watchScreen: WatchScreen {
        screen.flatMap(WatchScreen.init(rawValue:)) ?? .today
    }

    /// The welcome step to open directly, such as `welcome-height`.
    public var welcomeStep: WelcomeStep? {
        guard let screen, screen.hasPrefix("welcome-") else { return nil }
        return WelcomeStep(rawValue: String(screen.dropFirst("welcome-".count)))
    }

    /// Whether to welcome the user first. Demo data and screenshots go straight to their screen.
    public func showsWelcome(isDone: Bool) -> Bool {
        if restartsWelcome || welcomeStep != nil { return true }
        return !isDone && !usesDemoData && screen == nil
    }

    private static func value(after flag: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: flag),
              arguments.indices.contains(index + 1),
              !arguments[index + 1].hasPrefix("-")
        else { return nil }
        return arguments[index + 1]
    }
}

public enum DemoFile: String, Sendable {
    case new = "NEW", keep = "KEEP"
    /// A new file with nothing in it, like FLEX on a new Watch.
    case empty = "EMPTY"
}

/// Watch screens that screenshots can open directly. Raw values are
/// `FLEXScreen` names in scripts/watch-check.sh.
public enum WatchScreen: String, CaseIterable, Sendable {
    /// This week day by day, and the streak below it.
    case week, streak
    case today, before, lifting, rest, rating, interval, controls, exercises, finish, complications, quiet
    /// A workout that has just started, with touches off as under a hint of watchOS.
    case covered
    /// "Ready", 3, 2, 1, held still, and the rest halfway down to the effort.
    case starting, scrolling
    /// The rest before an exercise with a long name.
    case restNext = "rest-next"
    /// Squats to hill sprints, then the bike and a stretch.
    case handover, ready, count, sprint, recover, bike, hard, result, easy, stretch, holding
    /// The timers that belong to no workout: their settings, and running.
    case timers = "quick-intervals", timerWork = "quick-work", sprints = "quick-sprints", sprintRun = "quick-run"
}

extension DetailScreen {
    /// These open on top of Profile.
    public static let inProfile: Set<DetailScreen> = [.profile, .settings, .health, .yourData, .myGyms, .gymPage, .equipment, .importHistory, .importPreview, .progressPictures, .progressNew, .progressCompare]
}

/// Screens inside a tab that screenshots can open directly.
/// Raw values are `FLEXScreen` names in scripts/screenshots.sh.
public enum DetailScreen: String, CaseIterable, Sendable {
    /// The logo and the name, as FLEX opens.
    case launch
    case library, exercise, profile, targets
    /// Dash with "Pilatesmaxxing".
    case greeting
    /// The location look of a story.
    case sharePlace = "share-place"
    case shareMuscles = "share-muscles"
    case shareStickers = "share-stickers"
    case newExercise = "new-exercise"
    case workout
    case workoutOrder = "workout-order"
    case blockTypes = "block-types"
    case blockOptions = "block-options"
    case gyms, machine, routine
    case quickAdd = "quick-add"
    case routineName = "routine-name"
    case routineDays = "routine-days"
    case routineFill = "routine-fill"
    case routineWeek = "routine-week"
    case routineFinish = "routine-finish"
    case live, interval, finish
    /// A workout nobody has touched for 15 minutes, and for 30.
    case liveQuiet = "live-quiet"
    case liveForgotten = "live-forgotten"
    case bar
    /// The timers on the Start tab.
    case quickIntervals = "quick-intervals"
    case quickSprints = "quick-sprints"
    case exerciseBar = "exercise-bar"
    case exerciseMachine = "exercise-machine"
    case myGyms = "my-gyms"
    case gymPage = "gym"
    case liveList = "live-list"
    case livePlates = "live-plates"
    /// 1,000 lb on thin competition plates.
    case liveThousand = "live-thousand"
    case liveMinimized = "live-minimized"
    case liveRest = "live-rest"
    /// The ruler over a rest that counts up.
    case liveLimit = "live-limit"
    case liveComplete = "live-complete", liveLast = "live-last"
    /// The page of a finished workout, and of a planned one.
    case session
    case workoutPage = "workout-page"
    case editSession = "edit-session"
    case logsMonth = "logs-month"
    /// The shared picture of a workout, large.
    case story
    /// Words in the notes of past workouts.
    case searchNotes = "search-notes"
    /// Every week of the active routine.
    case planCalendar = "plan-calendar"
    case presets, preset, program
    /// Every saved and ready-made workout, and a ready-made one.
    case allWorkouts = "all-workouts"
    case createMenu = "create-menu"
    case onDemand = "on-demand"
    /// Gym words, and one of them on its sheet.
    case dictionary
    case dictionaryTempo = "dictionary-tempo"
    case dictionaryTerm = "dictionary-term"
    /// The second half of a plan's page.
    case presetDetails = "preset-details"
    case programDetails = "program-details"
    case routineDetails = "routine-details"
    case seasonPlanDetails = "season-plan-details"
    case programBuilder = "program-builder"
    case planMaker = "plan-maker"
    case rotation, equipment
    /// Photo sharing, and the audio apps.
    case share
    case storyCamera = "story-camera"
    case musicApps = "music-apps"
    case liveMusic = "live-music"
    case seasonPlan = "season-plan"
    case strengthBalance = "strength-balance"
    case shareSplit = "share-split"
    /// A plan file, before it is added.
    case planPreview = "plan-preview"
    /// The rule sheet of an exercise.
    case progression
    case importHistory = "import"
    /// The check before an import, with a small sample file.
    case importPreview = "import-preview"
    case progressPictures = "progress-pictures"
    case progressNew = "progress-new"
    case progressCompare = "progress-compare"
    case settings
    case yourData = "your-data"
    /// Apple Health, and what FLEX shows outside the app.
    case health, outside
    /// The pages behind Dash's cards.
    case streak, muscles, lifts
    /// One more week of the streak, right after the workout that won it.
    case streakWin = "streak-win"
    /// What START offers.
    case startMenu = "start-menu"
    /// The muscle page with the female body.
    case musclesFemale = "muscles-female"
    case trainingLoad = "training-load"
    /// Dash with too many sets for the chest, and the page that explains it.
    case loadWarning = "load-warning"
    case loadAdvice = "load-advice"
    case bodyWeight = "body-weight"
    case weightGoal = "weight-goal"
    case exerciseArt = "exercise-art"
}
