import FlexCore
import SwiftUI
import WatchKit

/// Today's workout first, then the rest of the week and the recent ones.
struct TodayView: View {
    @Environment(WatchModel.self) private var model
    @State private var path = NavigationPath()

    /// The two pages behind the card of this week.
    private enum WeekLink: Hashable { case week, streak }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    if model.plan.workouts.isEmpty {
                        empty
                    } else {
                        today
                        if let week = model.plan.training { weekCard(week) }
                        section("This week", coming)
                        section("Recent", model.plan.recent.map { Row(id: $0.id, label: nil, plan: WeekAhead.Plan($0)) })
                        if model.plan.week.isEmpty, model.plan.recent.isEmpty { section("Workouts", all) }
                    }
                    heading("Timers")
                    ForEach(QuickTimer.Tool.allCases) { timerRow($0) }
                    if WatchSync.shared != nil, model.plan.waiting > 0 {
                        Text("\(model.plan.waiting) \(model.plan.waiting == 1 ? "workout is" : "workouts are") saved here and will move to your iPhone.")
                            .font(.flexFootnote).foregroundStyle(Theme.textSecondary).padding(.top, 8)
                    }
                }
                .padding(.horizontal, 4)
            }
            .navigationTitle("Today")
            .navigationDestination(for: UUID.self) { id in
                if let workout = model.plan.workouts[id] { BeforeView(workout: workout) }
            }
            .navigationDestination(for: QuickTimer.Tool.self) { QuickTimerPage(timer: model.quick, tool: $0) }
            .navigationDestination(for: WeekLink.self) { link in
                if let week = model.plan.training {
                    WeekPages(week: week, days: week.days(ahead: model.plan.week, today: model.plan.today), today: model.plan.today, showsStreak: link == .streak) { path.append($0) }
                }
            }
        }
        .onAppear {
            guard path.isEmpty else { return }
            switch LaunchOptions.current.watchScreen {
            case .week: path.append(WeekLink.week)
            case .streak: path.append(WeekLink.streak)
            case .before: if let id = model.plan.workouts.values.first(where: { $0.name == "Push and pull" })?.id { path.append(id) }
            case .timers: path.append(QuickTimer.Tool.intervals)
            case .timerWork:
                model.quick.start(QuickIntervals.presets[0].timer, at: .now - 41) // in the second round
                path.append(QuickTimer.Tool.intervals)
            case .sprints: path.append(QuickTimer.Tool.sprints)
            case .sprintRun:
                model.quick.startSprint(at: .now - 7)
                path.append(QuickTimer.Tool.sprints)
            default: break
            }
        }
    }

    private struct Row: Identifiable {
        let id: UUID
        let label: String?
        let plan: WeekAhead.Plan
    }

    private var empty: some View {
        VStack(spacing: 8) {
            Image("classic-front").resizable().scaledToFit().frame(height: 80).accessibilityHidden(true)
            Text("No workouts yet").font(.flexHeadline).foregroundStyle(Theme.text)
            Text("Make one in FLEX on your iPhone, and it appears here.").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var today: some View {
        let plans = model.plan.week.plans(on: model.plan.today)
        if plans.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text("Rest day").font(.flexHeadline).foregroundStyle(Theme.text)
                if let next = model.plan.week.next(after: model.plan.today), let plan = next.plans.first {
                    Text("Next: \(plan.name) on \(Weekday.name(next.day.weekday))").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                }
            }
            .watchCard()
        } else {
            ForEach(plans) { plan in
                let isDone = model.plan.doneToday.contains(plan.id)
                row(Row(id: plan.id, label: isDone ? "Done today" : nil, plan: plan), isMain: !isDone)
            }
        }
    }

    /// The streak and seven dots. It opens the week and the streak.
    private func weekCard(_ week: TrainingWeek) -> some View {
        NavigationLink(value: WeekLink.week) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill").foregroundStyle(week.streak.weeks > 0 ? Theme.strainHigh : Theme.dotOff)
                    Text("\(week.streak.weeks) \(week.streak.weeks == 1 ? "week" : "weeks") in a row").font(.flexHeadline).foregroundStyle(Theme.text)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
                HStack(spacing: 0) {
                    ForEach(week.days(ahead: model.plan.week, today: model.plan.today)) { DayDot(state: $0.state, size: 15).frame(maxWidth: .infinity) }
                }
            }
            .padding(12)
            .background(Theme.surface, in: .rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Your week and streak")
        .accessibilityValue("\(week.streak.weeks) weeks in a row, \(week.done.count) of \(week.streak.planned) workouts this week")
    }

    /// Each workout once, on its next day.
    private var coming: [Row] {
        var seen = Set(model.plan.week.plans(on: model.plan.today).map(\.id))
        return model.plan.week.days.dropFirst().flatMap { day in
            day.plans.filter { seen.insert($0.id).inserted }.map { Row(id: $0.id, label: Weekday.name(day.day.weekday), plan: $0) }
        }
    }

    private var all: [Row] {
        model.plan.workouts.values.sorted { $0.name < $1.name }.map { Row(id: $0.id, label: nil, plan: WeekAhead.Plan($0)) }
    }

    @ViewBuilder
    private func section(_ title: String, _ rows: [Row]) -> some View {
        if !rows.isEmpty {
            heading(title)
            ForEach(rows) { row($0, isMain: false) }
        }
    }

    private func heading(_ title: String) -> some View {
        Text(title).font(.flexSubheadline).foregroundStyle(Theme.textSecondary).accessibilityAddTraits(.isHeader).padding(.top, 8)
    }

    private func timerRow(_ tool: QuickTimer.Tool) -> some View {
        NavigationLink(value: tool) {
            HStack(spacing: 8) {
                Image(systemName: tool.symbol).foregroundStyle(Theme.accentText).accessibilityHidden(true)
                Text(tool.title).font(.flexHeadline).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(minHeight: 24)
            .watchCard()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tool.title)
        .accessibilityHint("Only a timer. Nothing is logged.")
    }

    private func row(_ row: Row, isMain: Bool) -> some View {
        NavigationLink(value: row.id) {
            VStack(alignment: .leading, spacing: 2) {
                if let label = row.label { Text(label).font(.flexFootnote).foregroundStyle(Theme.accentText) }
                Text(row.plan.name).font(isMain ? .flexTitle : .flexHeadline).foregroundStyle(isMain ? Theme.onAccent : Theme.text)
                Text(row.plan.details).font(.flexFootnote).foregroundStyle(isMain ? Theme.onAccent : Theme.textSecondary)
            }
            .multilineTextAlignment(.leading)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isMain ? Theme.accent : Theme.surface, in: .rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}

/// The last look before Start: what it is, how long, how many sets, and how hard it was last time.
struct BeforeView: View {
    @Environment(WatchModel.self) private var model
    @AppStorage("effortScale") private var scale = EffortScale.rpe
    let workout: Workout
    private let phases: [TimelinePhase]
    private let length: (number: String, unit: String)?
    private let sets: Int

    init(workout: Workout) {
        self.workout = workout
        phases = workout.blocks.flatMap(\.timeline)
        let plan = WeekAhead.Plan(workout)
        sets = plan.sets
        let minutes = (workout.length.seconds + 30) / 60
        length = minutes > 0 ? (minutes < 100 ? ("\(minutes)", "min") : (String(format: "%.1f", Double(minutes) / 60), "h")) : nil
    }

    var body: some View {
        let last = model.plan.lastTimes[workout.id], isSmall = WKInterfaceDevice.current().screenBounds.width < 180
        ScrollView {
            VStack(alignment: .leading, spacing: isSmall ? 3 : 5) {
                Text(workout.type.title).font(.flexCaption).foregroundStyle(Theme.warningText)
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Theme.warningText.opacity(0.18), in: .rect(cornerRadius: 6))
                SlidingTitle(workout.name)
                    .font(.custom("InstrumentSerif-Italic", size: isSmall ? 24 : 28, relativeTo: .title2))
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 4) {
                    if let length { card("Time", value: "\(length.number) \(length.unit)") { number(length.number, length.unit) } }
                    card("Sets", value: "\(sets)") { number("\(sets)") }
                    if scale != .hidden {
                        card("Effort", value: last?.rpe.map { "\(scale.text($0)) last time" } ?? "Not rated yet") { effort(last?.rpe) }
                    }
                }
                if !isSmall { lastTime(last) }
                Button("Start") { Task { await model.start(workout.id) } }
                    .buttonStyle(WatchPrimaryStyle())
                    .disabled(model.isStarting)
                    .accessibilityLabel("Start \(workout.name)")
                if isSmall { lastTime(last) } // Start must be in view without scrolling
                TimelineBar(phases: phases).frame(height: 8).padding(.vertical, 4).accessibilityHidden(true)
                ForEach(workout.blocks) { block in
                    ForEach(block.exercises) { exercise in
                        if let name = model.exercise(exercise.exerciseId)?.name {
                            HStack(alignment: .firstTextBaseline) {
                                Text(name).foregroundStyle(Theme.text)
                                Spacer(minLength: 4)
                                Text("\(exercise.targets.count) \(exercise.targets.count == 1 ? "set" : "sets")").foregroundStyle(Theme.textSecondary).fixedSize()
                                    .accessibilityLabel("\(exercise.targets.count) sets")
                            }
                            .font(.flexFootnote)
                        }
                    }
                }
            }
            .padding(.top, isSmall ? -4 : -8)
        }
        .modifier(SideRoom())
    }

    private func lastTime(_ last: DoneWorkout?) -> some View {
        Text(last.map { "Last time \(day($0.day)) · \($0.details(scale))" } ?? "Your first time").font(.flexCaption).foregroundStyle(Theme.textSecondary)
            .lineLimit(1).minimumScaleFactor(0.8)
    }

    /// "Mon" within the last week, or "12 days ago"
    private func day(_ day: LocalDay) -> String {
        let ago = model.plan.today - day
        return ago == 0 ? "today" : ago < 7 ? String(Weekday.name(day.weekday).prefix(3)) : "\(ago) days ago"
    }

    private func card(_ title: String, value: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.flexCaption).foregroundStyle(Theme.textSecondary)
            content().frame(height: 25)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: .rect(cornerRadius: 10))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }

    private func number(_ text: String, _ unit: String = "") -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(text).font(.custom("InstrumentSerif-Regular", fixedSize: 26)).foregroundStyle(Theme.text)
            if !unit.isEmpty { Text(unit).font(.flexCaption).foregroundStyle(Theme.textSecondary) }
        }
    }

    private func effort(_ rpe: Double?) -> some View {
        let lit = rpe.map { Effort.step($0) + 1 } ?? 0
        return HStack(spacing: 2) {
            ForEach(0..<Effort.choices.count, id: \.self) { step in
                Capsule().fill(step < lit ? rpe.map(Effort.faceColor) ?? Theme.dotOff : Theme.dotOff).frame(maxWidth: 4).frame(height: 16)
            }
        }
    }
}
