import FlexCore
import SwiftUI

/// Streak, last workout, next session, muscles, load, body weight and lifts (N1).
struct DashView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var textSize
    @AppStorage("weekStart") private var weekStart = WeekStart.local
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    @State private var data: DashData?
    @State private var path: [Route] = []
    @State private var titleBottom: CGFloat = 0
    @State private var hasOpenedDetail = false
    @State private var showsWeeks = false
    /// The plain hello, until the profile is known a moment later.
    @State private var greeting = Greeting.all(.init(hour: Calendar.current.component(.hour, from: .now)))[0]
    @State private var hasGreeted = false
    @State private var greetedAt = Date()
    /// Goes to the START tab.
    let onStart: () -> Void

    enum Route: Hashable { case streak, muscles, load, weight, addWeight, lifts, balance, advice, session(UUID) }

    private struct Reload: Equatable {
        let version: Int, isActive: Bool, weight: BodyWeight?, start: WeekStart, sessions: Int
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    DisplayTitle(lead: greeting.lead, accent: greeting.accent, isOneWord: greeting.isOneWord).largeTitle(bottom: $titleBottom).padding(.bottom, 12)
                    if let data { cards(data) }
                }
                .padding(16)
                .headerPage()
            }
            .collapsingHeader("Dashboard", below: titleBottom)
            .profileButton()
            .tabBarRoom()
            .background(ScreenBackground())
            .navigationDestination(for: Route.self) { route in
                if let data { page(route, data) }
            }
        }
        // A new one after a while away, never while the user looks at it.
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { greetedAt = .now }
            if phase == .active, greetedAt.timeIntervalSinceNow < -600 { greet() }
        }
        .onChange(of: model.today.isDoneToday, initial: true) { old, isDone in
            if !hasGreeted || old != isDone { greet() }
        }
        .task(id: Reload(
            version: model.historyVersion, isActive: scenePhase == .active, weight: model.bodyWeight, start: weekStart, sessions: model.weeklySessions
        )) {
            let loaded = await model.dash()
            guard !Task.isCancelled else { return }
            if data != loaded { data = loaded }
            openDetail()
        }
    }

    /// Always the same for demo data, so that screenshots can be compared.
    private func greet() {
        let last = hasGreeted ? greeting : nil
        hasGreeted = true
        if LaunchOptions.current.usesDemoData {
            greeting = LaunchOptions.current.detail == .greeting ? Greeting.maxxing[1] : Greeting.all(.morning)[0]
            return
        }
        var random = SystemRandomNumberGenerator()
        greeting = Greeting.pick(
            hour: Calendar.current.component(.hour, from: .now), for: model.profile, isDone: model.today.isDoneToday, not: last, using: &random
        )
    }

    @ViewBuilder
    private func page(_ route: Route, _ data: DashData) -> some View {
        switch route {
        case .streak: StreakPage(streak: data.streak, today: data.today, start: weekStart)
        case .muscles: MusclePage(stats: data.muscles)
        case .load: LoadPage(data: data)
        case .advice: if let warning = data.warning { LoadAdvicePage(warning: warning, data: data) } else { LoadPage(data: data) }
        case .weight: WeightPage(weights: data.weights)
        case .addWeight: AnswerPage(step: .weight, model: model)
        case .lifts: LiftsPage(data: data)
        case .balance: BalancePage(lifts: data.lifts)
        case .session(let id): SessionPage(id: id)
        }
    }

    @ViewBuilder
    private func cards(_ data: DashData) -> some View {
        next
        VStack(alignment: .leading, spacing: 12) {
            NavigationLink(value: Route.muscles) { MuscleCard(stats: data.muscles) }.buttonStyle(.plain)
            if let warning = data.warning {
                Divider()
                LoadWarningRow(warning: warning)
            }
        }
        .card()
        let columns = textSize.isAccessibilitySize ? 1 : 2
        Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            if columns == 1 {
                GridRow { streak(data) }
                GridRow { load(data) }
                GridRow { last(data) }
                GridRow { weight(data) }
                GridRow { lifts(data) }
            } else {
                GridRow { streak(data); load(data) }
                GridRow { last(data); weight(data) }
                GridRow { lifts(data).gridCellColumns(2) }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Cards

    @ViewBuilder
    private var next: some View {
        if model.routineToday != nil {
            HStack(spacing: 12) {
                Button(action: onStart) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Next session").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                            switch model.today.nextUp {
                            case .workout(let id): nextText(model.workout(id)?.name, "Today")
                            case .rest(_, let id, let day): nextText(id.flatMap(model.workout)?.name, day.map(Weekday.name) ?? (model.today.isDoneToday ? "Done for today" : ""))
                            }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "play.fill").foregroundStyle(Theme.accentText).accessibilityHidden(true)
                    }
                    .contentShape(.rect)
                    .accessibilityElement(children: .combine)
                }
                if !model.today.isRotation {
                    Button { showsWeeks = true } label: {
                        Image(systemName: "calendar").foregroundStyle(Theme.accentText).frame(width: 44, height: 44).contentShape(.rect)
                    }
                    .accessibilityLabel("View weeks ahead")
                }
            }
            .buttonStyle(.plain)
            .card()
            .sheet(isPresented: $showsWeeks) { WeeksAheadView(start: weekStart) }
        } else {
            Button(action: onStart) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Next session").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                    Text(model.activeProgram == nil ? "Nothing planned" : "Nothing this week").font(.flexTitle).foregroundStyle(Theme.text)
                    Text("Make a routine active, or start any workout.").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                }
                .multilineTextAlignment(.leading)
                .card()
                .contentShape(.rect)
                .accessibilityElement(children: .combine)
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private func nextText(_ name: String?, _ day: String) -> some View {
        Text(name ?? "Rest").font(.flexTitle).foregroundStyle(Theme.text)
        if !day.isEmpty { Text(day).font(.flexSubheadline).foregroundStyle(Theme.textSecondary) }
    }

    private func streak(_ data: DashData) -> some View {
        let streak = data.streak, today = data.today
        return NavigationLink(value: Route.streak) {
            StatCard(title: "Streak", value: "\(streak.weeks)", unit: streak.weeks == 1 ? "week" : "weeks", detail: streak.detail(on: today)) {
                FlameView(lit: DotFlame.lit(streak, on: today), color: streak.color(on: today)).frame(height: 56).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func load(_ data: DashData) -> some View {
        NavigationLink(value: Route.load) {
            StatCard(title: "Training load", detail: data.load.state == .buildingBaseline ? "Needs four weeks of workouts" : "Past 7 days against 28") {
                MiniBars(values: data.recentLoads.map(\.value), bright: 7)
                Text(data.load.state.title).font(.flexTitle).foregroundStyle(data.load.state.color).padding(.top, 4)
            }
        }
    }

    @ViewBuilder
    private func last(_ data: DashData) -> some View {
        if let last = data.last {
            NavigationLink(value: Route.session(last.id)) {
                StatCard(title: "Last workout", detail: last.details) {
                    Text(last.name).font(.flexTitle).foregroundStyle(Theme.text).multilineTextAlignment(.leading)
                    Text(last.day.text(.short)).font(.flexSubheadline).foregroundStyle(Theme.text)
                }
            }
        } else {
            StatCard(title: "Last workout", detail: "Finish a workout to see it here.") { EmptyView() }
        }
    }

    private func weight(_ data: DashData) -> some View {
        let values = data.weights.suffix(12).map { $0.weight.converted(to: unit) }
        return NavigationLink(value: Route.weight) {
            StatCard(
                title: "Body weight", value: values.last.map { rounded($0) }, unit: unit.rawValue,
                detail: rate(data.weights) ?? (values.isEmpty ? "Add your weight to start." : "Add it weekly to see a trend.")
            ) {
                if values.count > 1 { Sparkline(values: values.map(\.kilograms)) }
            }
        }
    }

    private func rate(_ weights: [BodyWeight]) -> String? {
        Training.weeklyRate(weights, now: .now).map { WeightPage.rateText($0, unit) }
    }

    private func rounded(_ weight: Weight) -> String { (Double(weight.hundredths) / 100).formatted(.number.precision(.fractionLength(0...1))) }

    private func lifts(_ data: DashData) -> some View {
        let best = data.lifts.first
        let percent = best?.percent(ofBodyWeight: model.bodyWeight?.weight).map { ", \($0)% of your body weight" } ?? ""
        return NavigationLink(value: Route.lifts) {
            StatCard(
                title: "Total lifted", value: unit.number(kilograms: data.kilograms), unit: unit.rawValue,
                detail: best.map { "Best lift: \($0.name), \(unit.text(kilograms: $0.kilograms))\(percent)" } ?? "Log a set with a weight to start."
            ) { EmptyView() }
        }
    }

    /// Opens the page named in the launch arguments, for screenshots.
    private func openDetail() {
        guard !hasOpenedDetail, let detail = LaunchOptions.current.detail else { return }
        hasOpenedDetail = true
        switch detail {
        case .streak: path = [.streak]
        case .muscles, .musclesFemale: path = [.muscles]
        case .trainingLoad: path = [.load]
        case .loadAdvice: path = [.advice]
        case .bodyWeight, .weightGoal: path = [.weight]
        case .lifts: path = [.lifts]
        case .strengthBalance: path = [.lifts, .balance]
        default: break
        }
    }
}

/// The muscle map of the past 7 days, with the three muscles that did most.
private struct MuscleCard: View {
    let stats: MuscleStats
    private var tooMuch: [Muscle] { stats.overloads.map(\.muscle) }

    var body: some View {
        let top = stats.ranked(.volume).prefix(3)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Muscles").font(.flexSubheadlineMedium).foregroundStyle(Theme.text)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.flexFootnote).foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 20) { content(top) }
                VStack(alignment: .leading, spacing: 16) { content(top) }
            }
            Text(top.isEmpty ? "No sets in the past 7 days." : "Sets in the past 7 days").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Muscles")
        .accessibilityValue(top.isEmpty ? "No sets in the past 7 days" : top.map { "\($0.title), \(stats.setText($0))\(tooMuch.contains($0) ? ", more than usual" : "")" }.joined(separator: ". "))
    }

    @ViewBuilder
    private func content(_ top: ArraySlice<Muscle>) -> some View {
        HStack(spacing: 12) {
            ForEach(BodySide.allCases, id: \.self) { MuscleMapView(side: $0, muscles: stats.map(.volume), tooMuch: tooMuch).frame(height: 190) }
        }
        VStack(alignment: .leading, spacing: 10) {
            ForEach(top, id: \.self) { muscle in
                VStack(alignment: .leading, spacing: 0) {
                    Text(muscle.title).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                    Text(stats.setText(muscle)).font(.flexHeadline).foregroundStyle(Theme.text)
                }
            }
        }
        .frame(minWidth: 100, maxWidth: .infinity, alignment: .leading)
    }
}

extension TrainingState {
    /// Orange and red only when it is too much. The title says it in words.
    var color: Color {
        switch self {
        case .overtrained: Theme.strainOver
        case .overtrainingRisk: Theme.strainHigh
        default: Theme.text
        }
    }
}

extension MuscleStats {
    /// "12 sets" or "7.5 sets"
    func setText(_ muscle: Muscle) -> String {
        let count = sets[muscle] ?? 0
        return "\(count.formatted(.number.precision(.fractionLength(0...1)))) \(count == 1 ? "set" : "sets")"
    }
}
