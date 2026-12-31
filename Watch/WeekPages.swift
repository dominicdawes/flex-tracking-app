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

    var symbol: String {
        switch self {
        case .done: "checkmark"
        case .today: "play.fill"
        case .planned: "dumbbell.fill"
        case .rest: "moon.fill"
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

/// One capsule a day. The one in the middle is large, with its workout below.
private struct WeekPage: View {
    @AppStorage("effortScale") private var scale = EffortScale.rpe
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let days: [TrainingWeek.Day]
    let today: LocalDay
    let onOpen: (UUID) -> Void
    @State private var picked: Int?

    var body: some View {
        GeometryReader { page in
            let isSmall = page.size.width < 180, width: CGFloat = isSmall ? 40 : 52, height = min(page.size.height * 0.52, 98)
            VStack(spacing: 0) {
                Text("This week").font(.custom("InstrumentSerif-Italic", fixedSize: isSmall ? 20 : 25)).foregroundStyle(Theme.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                ScrollView(.horizontal) {
                    HStack(spacing: 2) {
                        ForEach(days) { day in
                            Button { tap(day) } label: { capsule(day, width: width, height: height) }
                                .buttonStyle(.plain)
                                .scrollTransition(.interactive, axis: .horizontal) { [reduceMotion] view, phase in
                                    view.scaleEffect(reduceMotion ? 1 : 1 - min(abs(phase.value), 1) * 0.3).opacity(1 - min(abs(phase.value), 1) * 0.45)
                                }
                                .accessibilityLabel(Weekday.name(day.day.weekday))
                                .accessibilityValue([status(day), title(day)].joined(separator: ", "))
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, (page.size.width - width) / 2, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $picked, anchor: .center)
                .scrollIndicators(.hidden)
                .frame(height: height)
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

    private func capsule(_ day: TrainingWeek.Day, width: CGFloat, height: CGFloat) -> some View {
        let isDone = day.state == .done
        return VStack(spacing: 6) {
            Text(Weekday.name(day.day.weekday).prefix(1)).font(.flexTitle)
            Image(systemName: day.state.symbol).font(.system(size: 14, weight: .bold)).foregroundStyle(isDone ? Theme.onAccent : day.state.color)
        }
        .foregroundStyle(isDone ? Theme.onAccent : Theme.text)
        .frame(width: width, height: height)
        .background(isDone ? Theme.accent : day.state == .rest ? Theme.surface : Theme.surfaceRaised, in: .capsule)
        .overlay { if day.state == .today || day.state == .planned { Capsule().strokeBorder(day.state.color, lineWidth: 2) } }
        .contentShape(.capsule)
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
        guard let first = names.first else { return day.day < today ? "No workout" : "Rest day" }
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
