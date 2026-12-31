import FlexCore
import SwiftUI
import WatchKit

/// This week day by day, and below it the streak. watchOS draws the dots beside the Crown.
struct WeekPages: View {
    let week: TrainingWeek
    let days: [TrainingWeek.Day]
    let today: LocalDay
    @State var showsStreak: Bool
    let onOpen: (UUID) -> Void

    var body: some View {
        TabView(selection: $showsStreak) {
            WeekPage(days: days, today: today, onOpen: onOpen).modifier(LowPage()).tag(false)
            StreakPage(week: week, days: days, today: today).modifier(LowPage()).tag(true)
        }
        .tabViewStyle(.verticalPage)
    }
}

/// These pages have no dots at the bottom, so they may use that room.
private struct LowPage: ViewModifier {
    func body(content: Content) -> some View {
        let height = WKInterfaceDevice.current().screenBounds.height
        content.modifier(SideRoom()).padding(.bottom, height > 235 ? -26 : height > 205 ? -18 : -12)
    }
}

extension TrainingWeek.Day.State {
    var color: Color {
        switch self {
        case .done, .today: Theme.accentText
        case .planned: Theme.infoText
        case .rest: Theme.textSecondary
        }
    }
}

/// Lime with a tick for a day that is done, a ring for today, a dot for what is planned.
struct DayDot: View {
    let state: TrainingWeek.Day.State
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle().fill(state == .done ? Theme.accent : Theme.surfaceRaised)
            switch state {
            case .done: Image(systemName: "checkmark").font(.system(size: size * 0.46, weight: .bold)).foregroundStyle(Theme.onAccent)
            case .today: Circle().strokeBorder(Theme.accent, lineWidth: 2)
            case .planned: Circle().fill(Theme.textSecondary).frame(width: size * 0.2, height: size * 0.2)
            case .rest: EmptyView()
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// How large a capsule is and where it stands, by its distance from the middle in days. The gaps
/// between them always look the same, and the third one is only a sliver at the edge.
private struct CapsulePlace {
    let width: CGFloat, height: CGFloat, x: CGFloat
    /// How much of the letter and the icons shows.
    let content: Double

    /// `distance` is negative to the left. `large` is the capsule in the middle, `pitch` the width of a day.
    init(distance: Double, large: CGSize, pitch: CGFloat) {
        let far = min(abs(distance), 3), gap: CGFloat = 5
        let widths = [1, 0.78, 0.22, 0.0].map { $0 * large.width }, heights = [1, 0.77, 0.53, 0.4].map { $0 * large.height }
        var centers: [CGFloat] = [0]
        for step in 1...3 { centers.append(centers[step - 1] + widths[step - 1] / 2 + gap + widths[step] / 2) }
        func between(_ values: [CGFloat]) -> CGFloat {
            let step = min(Int(far), 2)
            return values[step] + (values[step + 1] - values[step]) * (far - Double(step))
        }
        width = between(widths)
        height = between(heights)
        // Every day has the same width in the scroll view, so that it stops on each. This moves the drawing to its real place.
        x = (distance < 0 ? -1 : 1) * (between(centers) - far * pitch)
        content = max(0, 1 - max(0, far - 1) * 1.8)
    }
}

/// One capsule a day. The one in the middle is large, with its workout below.
private struct WeekPage: View {
    @AppStorage("effortScale") private var scale = EffortScale.rpe
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(WatchModel.self) private var model
    let days: [TrainingWeek.Day]
    let today: LocalDay
    let onOpen: (UUID) -> Void
    @State private var picked: Int?
    /// The day in the middle, counted from the first. In between while a finger scrolls.
    @State private var middle: Double?

    var body: some View {
        GeometryReader { page in
            let isSmall = page.size.width < 180, large = CGSize(width: isSmall ? 42 : 54, height: min(page.size.height * 0.52, 100)), pitch = large.width + 4
            let now = middle ?? Double(days.firstIndex { $0.day == today } ?? 0)
            VStack(spacing: 0) {
                Text("This week").font(.custom("InstrumentSerif-Italic", fixedSize: isSmall ? 20 : 25)).foregroundStyle(Theme.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                ScrollView(.horizontal) {
                    HStack(spacing: 0) {
                        ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                            let place = CapsulePlace(distance: Double(index) - now, large: large, pitch: pitch)
                            Button { tap(day) } label: { capsule(day, place, isSmall: isSmall) }
                                .buttonStyle(.plain)
                                .offset(x: place.x)
                                .frame(width: pitch, height: large.height)
                                .accessibilityLabel(Weekday.name(day.day.weekday))
                                .accessibilityValue([status(day), title(day)].joined(separator: ", "))
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, (page.size.width - pitch) / 2, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $picked, anchor: .center)
                .scrollIndicators(.hidden)
                .onScrollGeometryChange(for: Double.self) { Double(($0.contentOffset.x + $0.contentInsets.leading) / pitch) } action: { middle = $1 }
                .frame(height: large.height)
                Spacer(minLength: 2)
                if let day = days.first(where: { $0.id == picked }) { text(day) }
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .onAppear { if picked == nil { picked = today.number } }
    }

    /// A tap brings a day to the middle. The one that is there opens its workout.
    private func tap(_ day: TrainingWeek.Day) {
        if day.id == picked {
            if day.done.isEmpty, let plan = day.plans.first { onOpen(plan.id) }
        } else {
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) { picked = day.id }
        }
    }

    /// The letter, what kind of training, and whether it is done or waiting.
    private func capsule(_ day: TrainingWeek.Day, _ place: CapsulePlace, isSmall: Bool) -> some View {
        let isDone = day.state == .done, ink = isDone ? Theme.onAccent : day.state.color
        return VStack(spacing: isSmall ? 3 : 5) {
            Text(Weekday.name(day.day.weekday).prefix(1)).font(.flexTitle).foregroundStyle(isDone ? Theme.onAccent : Theme.text)
            Image(systemName: symbol(day)).font(.system(size: isSmall ? 13 : 16, weight: .bold)).foregroundStyle(ink).frame(height: isSmall ? 14 : 18)
            switch day.state {
            case .done:
                Image(systemName: "checkmark").font(.system(size: isSmall ? 8 : 10, weight: .heavy)).foregroundStyle(Theme.accent)
                    .frame(width: isSmall ? 16 : 20, height: isSmall ? 16 : 20)
                    .background(Theme.onAccent, in: .circle)
            case .today: Image(systemName: "play.fill").font(.system(size: isSmall ? 10 : 13)).foregroundStyle(ink).frame(height: isSmall ? 16 : 20)
            case .planned, .rest: EmptyView()
            }
        }
        .fixedSize()
        .scaleEffect(place.height / 100 * (isSmall ? 1.18 : 1))
        .opacity(place.content)
        .frame(width: place.width, height: place.height)
        .background(isDone ? Theme.accent.mix(with: .black, by: min(0.3, (1 - place.content) * 0.1 + (1 - place.width / 54) * 0.9)) : day.state == .rest ? Theme.surface : Theme.surfaceRaised, in: .capsule)
        .overlay { if day.state == .today || day.state == .planned { Capsule().strokeBorder(day.state.color, lineWidth: 2) } }
        .contentShape(.capsule)
    }

    private func symbol(_ day: TrainingWeek.Day) -> String {
        if day.isActiveRest { return WorkoutType.activeRestSymbol }
        // A workout deleted since then has no type any more.
        guard let id = day.done.isEmpty ? day.plans.first?.id : day.done.first?.workoutId else { return day.done.isEmpty ? "moon.fill" : WorkoutType.lifting.symbol }
        return (model.plan.workouts[id]?.type ?? .lifting).symbol
    }

    private func text(_ day: TrainingWeek.Day) -> some View {
        VStack(spacing: 1) {
            Text(status(day)).font(.flexCaption).foregroundStyle(day.state.color)
            Text(title(day)).font(.flexHeadline).foregroundStyle(Theme.text)
            Text(details(day)).font(.flexCaption).foregroundStyle(Theme.textSecondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 8)
        .accessibilityHidden(true) // the capsule says it
    }

    /// "Tue, done", "Today" or "Fri, coming up"
    private func status(_ day: TrainingWeek.Day) -> String {
        let name = day.day == today ? "Today" : String(Weekday.name(day.day.weekday).prefix(3))
        switch day.state {
        case .done: return "\(name), done"
        case .planned: return "\(name), coming up"
        case .today, .rest: return name
        }
    }

    private func title(_ day: TrainingWeek.Day) -> String {
        let names = day.done.isEmpty ? day.plans.map(\.name) : day.done.map(\.name)
        guard let first = names.first else { return day.isActiveRest ? "Active rest" : day.day < today ? "No workout" : "Rest day" }
        return names.count == 1 ? first : "\(first) + \(names.count - 1)"
    }

    private func details(_ day: TrainingWeek.Day) -> String {
        day.done.first?.details(scale) ?? day.plans.first?.details ?? " "
    }
}

/// Weeks in a row, this week's days, and how many workouts are left. The streak counts
/// weeks, because one that counts days would punish rest.
private struct StreakPage: View {
    let week: TrainingWeek
    let days: [TrainingWeek.Day]
    let today: LocalDay

    var body: some View {
        let streak = week.streak
        GeometryReader { page in
            let isSmall = page.size.width < 180
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "flame.fill").font(.system(size: isSmall ? 26 : 34))
                        .foregroundStyle(streak.weeks > 0 ? LinearGradient(colors: [Theme.warningText, Theme.strainHigh, Theme.strainOver], startPoint: .bottom, endPoint: .top)
                            : LinearGradient(colors: [Theme.dotOff], startPoint: .top, endPoint: .bottom))
                    Text("\(streak.weeks)").font(.custom("InstrumentSerif-Regular", fixedSize: isSmall ? 38 : 48)).foregroundStyle(Theme.text)
                    Text(streak.weeks == 1 ? "week in\na row" : "weeks in\na row").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                }
                .frame(height: isSmall ? 32 : 42)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Streak")
                .accessibilityValue("\(streak.weeks) \(streak.weeks == 1 ? "week" : "weeks") in a row")
                line
                HStack(spacing: 0) {
                    ForEach(days) { day in
                        VStack(spacing: 3) {
                            DayDot(state: day.state, size: isSmall ? 18 : 22)
                            Text(Weekday.name(day.day.weekday).prefix(1)).font(.flexTab).foregroundStyle(day.day == today ? Theme.text : Theme.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .accessibilityHidden(true) // the page above says each day
                line
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text("\(streak.days.count)").font(.flexTitle).foregroundStyle(Theme.text)
                        Text("/ \(streak.planned) workouts").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                        Spacer(minLength: 0)
                        if !isSmall { Text(streak.isMet ? "Done" : "\(streak.needed) to go").font(.flexCaption).foregroundStyle(Theme.textSecondary) }
                    }
                    Capsule().fill(Theme.surfaceRaised).frame(height: isSmall ? 6 : 8)
                        .overlay(alignment: .leading) {
                            GeometryReader { bar in
                                Capsule().fill(Theme.accent).frame(width: bar.size.width * min(Double(streak.days.count) / Double(streak.planned), 1))
                            }
                        }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("This week")
                .accessibilityValue("\(streak.days.count) of \(streak.planned) workouts")
            }
            .lineLimit(2)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .padding(.horizontal, 8)
            .frame(width: page.size.width, height: page.size.height)
        }
    }

    private var line: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 3)
            Rectangle().fill(Theme.border).frame(height: 1)
            Spacer(minLength: 3)
        }
    }
}
