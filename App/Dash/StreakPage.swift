import FlexCore
import SwiftUI

/// The count, this week's days, what is still needed, and freezes (S46).
struct StreakPage: View {
    @Environment(AppModel.self) private var model
    @State private var sessions = 3
    let streak: Streak
    let today: LocalDay
    let start: WeekStart

    var body: some View {
        let mood = streak.mood(on: today)
        ScrollView {
            VStack(spacing: 20) {
                HStack(spacing: 24) {
                    FlameView(lit: DotFlame.lit(streak, on: today), color: streak.color(on: today)).frame(height: 180)
                    VStack(alignment: .leading, spacing: 0) {
                        SteadyNumber(text: "\(streak.weeks)")
                        Text(streak.weeks == 1 ? "week" : "weeks").font(.flexTitle).foregroundStyle(Theme.textSecondary)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Streak")
                    .accessibilityValue("\(streak.weeks) \(streak.weeks == 1 ? "week" : "weeks")")
                }
                .padding(.vertical, 12)
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 8) {
                        if mood == .danger { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.warningText).accessibilityHidden(true) }
                        Text(streak.title(on: today)).font(.flexTitle).foregroundStyle(Theme.text)
                    }
                    StreakWeek(streak: streak, today: today)
                    Text(progress).foregroundStyle(Theme.text)
                }
                .card()
                freezes
                goal
                VStack(alignment: .leading, spacing: 8) {
                    Text("How it works").font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                    Text("A week counts when you finish the sessions you planned, on any day. Rest days never break it. Four weeks in a row earn a freeze, and you can hold two. A missed week uses one by itself.")
                        .foregroundStyle(Theme.textSecondary)
                }
                .card()
            }
            .padding(16)
        }
        .tabBarRoom()
        .background(ScreenBackground())
        .navigationTitle("Streak")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var progress: String {
        streak.isMet ? "\(streak.days.count) of \(streak.planned) sessions. \(streak.detail(on: today))." : "\(streak.days.count) of \(streak.planned) sessions done. \(streak.detail(on: today))."
    }

    private var freezes: some View {
        HStack(alignment: .center, spacing: 16) {
            HStack(spacing: 6) {
                ForEach(0..<Streak.mostFreezes, id: \.self) { place in
                    Image(systemName: "snowflake").font(.title3).foregroundStyle(place < streak.freezes ? Theme.infoText : Theme.dotOff)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(streak.freezes) \(streak.freezes == 1 ? "freeze" : "freezes")").font(.flexHeadline).foregroundStyle(Theme.text)
                Text(freezeText).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
            }
        }
        .card()
        .accessibilityElement(children: .combine)
    }

    private var freezeText: String {
        if streak.usedFreeze { return "One saved your streak last week." }
        if streak.freezes == Streak.mostFreezes { return "You hold as many as you can." }
        let left = Streak.weeksForAFreeze - streak.finished % Streak.weeksForAFreeze
        return "\(left) more \(left == 1 ? "week" : "weeks") in a row \(left == 1 ? "earns" : "earn") one."
    }

    @ViewBuilder
    private var goal: some View {
        if let routine = model.routineToday, routine.trainingDays > 0 {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(streak.planned) sessions a week").font(.flexHeadline).foregroundStyle(Theme.text)
                Text("From \(routine.name). A new plan never changes past weeks.").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
            }
            .card()
            .accessibilityElement(children: .combine)
        } else {
            ValueStepper(title: "Sessions a week", value: "\(sessions)", range: 1...14, step: 1, amount: $sessions)
                .card()
                .onChange(of: sessions) { model.setWeeklySessions(sessions) }
                .onAppear { sessions = model.weeklySessions }
        }
    }
}

/// This week, one circle a day.
struct StreakWeek: View {
    let streak: Streak
    let today: LocalDay

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { step in
                let day = streak.weekStart + step, isDone = streak.days.contains(day)
                VStack(spacing: 6) {
                    Text(Weekday.letter(day.weekday)).font(.flexCaption).foregroundStyle(Theme.textSecondary)
                    Circle()
                        .fill(isDone ? Theme.accent : Theme.surfaceRaised)
                        .overlay {
                            if isDone { Image(systemName: "checkmark").font(.flexFootnote).foregroundStyle(Theme.onAccent) }
                            if day == today { Circle().strokeBorder(Theme.accentText, lineWidth: 2) }
                        }
                        .frame(maxWidth: 40)
                        .aspectRatio(1, contentMode: .fit)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Weekday.name(day.weekday))
                .accessibilityValue(isDone ? "Trained" : day > today ? "To come" : day == today ? "Today" : "No workout")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}
