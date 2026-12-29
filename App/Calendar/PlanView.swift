import FlexCore
import SwiftUI

/// The active plan's week or month, and what the picked day holds (S54).
struct PlanView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("weekStart") private var weekStart = WeekStart.local
    @State private var calendar: PlanCalendar?
    @State private var selected = LocalDay(.now, in: .current)
    /// Any day of the page that shows.
    @State private var shown = LocalDay(.now, in: .current)
    @State private var showsMonth = false
    @State private var showsWeeks = LaunchOptions.current.detail == .planCalendar
    @State private var opened: OpenedSession?

    private struct Reload: Equatable {
        let version: Int, routines: [Routine], programs: [Program], workouts: [Workout], month: MonthGrid
    }

    var body: some View {
        let grid = MonthGrid(containing: shown, start: weekStart)
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Plan").font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Button { showsMonth.toggle() } label: {
                    Image(systemName: showsMonth ? "list.bullet" : "calendar").foregroundStyle(Theme.accentText).frame(width: 44, height: 44).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(showsMonth ? "Show week" : "Show month")
            }
            if let calendar {
                VStack(spacing: 12) {
                    PageButtons(title: title(calendar), unit: showsMonth ? "month" : "week", onMove: move)
                    if showsMonth {
                        MonthView(grid: grid, calendar: calendar, selected: selected) { selected = $0 }
                    } else {
                        WeekStrip(days: calendar.week(of: shown, start: weekStart), today: calendar.today, selected: selected) { selected = $0 }
                    }
                }
                .swipesPages(move)
                CalendarKey()
                DayItems(day: calendar.day(selected)) { opened = OpenedSession(id: $0) }
                Button("Weeks ahead", systemImage: "calendar.day.timeline.left") { showsWeeks = true }
                    .foregroundStyle(Theme.accentText)
                    .frame(minHeight: 44)
                    .buttonStyle(.plain)
            }
        }
        .card()
        .task(id: Reload(version: model.historyVersion, routines: model.routines, programs: model.programs, workouts: model.workouts, month: grid)) {
            // A week at either end can reach into the next month.
            let loaded = await model.calendar(from: grid.first - 14, through: grid.first + 45)
            if !Task.isCancelled { calendar = loaded }
        }
        .sheet(isPresented: $showsWeeks) { WeeksAheadView(start: weekStart) }
        .sheet(item: $opened) { SessionSheet(id: $0.id) }
    }

    private func title(_ calendar: PlanCalendar) -> String {
        if showsMonth { return shown.number(style: .month) }
        if let stage = calendar.stage(on: shown) { return stage.text }
        let first = shown.weekStart(firstWeekday: weekStart.weekday), now = calendar.today.weekStart(firstWeekday: weekStart.weekday)
        return switch (first - now) / 7 {
        case 0: "This week"
        case 1: "Next week"
        case -1: "Last week"
        default: "Week of \(first.text(.short))"
        }
    }

    private func move(_ change: Int) {
        shown = showsMonth ? MonthGrid(containing: shown, start: weekStart).moved(by: change, start: weekStart).first : shown + change * 7
    }
}

struct OpenedSession: Identifiable { let id: UUID }

/// A finished workout on top of any screen.
struct SessionSheet: View {
    @Environment(\.dismiss) private var dismiss
    let id: UUID

    var body: some View {
        NavigationStack {
            SessionPage(id: id).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
    }
}

/// The picked day's workouts. A planned one opens its page, which has Edit.
private struct DayItems: View {
    let day: PlanCalendar.Day
    let onOpen: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(day.day.text(.short)).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
            if day.isTarget { Label("Target date", systemImage: "flag.fill").foregroundStyle(Theme.accentText) }
            if day.items.isEmpty { Text("Rest").foregroundStyle(Theme.text) }
            ForEach(day.items) { item in
                switch item.kind {
                case .session(let id): Button { onOpen(id) } label: { row(item) }.buttonStyle(.plain)
                case .workout(let id): NavigationLink(value: WorkoutsView.Route.workout(id)) { row(item) }.buttonStyle(.plain)
                case .activeRest: Text(item.name).foregroundStyle(Theme.text)
                }
            }
        }
    }

    private func row(_ item: PlanCalendar.Item) -> some View {
        HStack(spacing: 12) {
            Image(systemName: item.symbol).foregroundStyle(item.mark.color).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.flexHeadline).foregroundStyle(Theme.text)
                Text(item.mark.title).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.flexFootnote).foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
        }
        .frame(minHeight: 44)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Every week of the plan, one row a day (S52).
struct WeeksAheadView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var weeks: [Week] = []
    @State private var name = ""
    let start: WeekStart

    private struct Week: Identifiable {
        let id: Int
        let title: String
        /// "Dec 27 – Jan 2 · 2 of 4 sessions done"
        let detail: String
        let days: [PlanCalendar.Day]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    ForEach(weeks) { week in
                        VStack(alignment: .leading, spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(week.title).font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                                Text(week.detail).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                            }
                            ForEach(week.days) { row($0) }
                        }
                    }
                }
                .padding(16)
            }
            .background(ScreenBackground())
            .navigationTitle(name.isEmpty ? "Weeks ahead" : name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .task {
            let today = LocalDay(.now, in: .current)
            let calendar = await model.calendar(from: today - 7, through: today)
            name = calendar.name ?? ""
            weeks = calendar.weeksAhead(start: start).enumerated().map { index, days in
                // The stage of a day in the middle, because a program can start on any weekday.
                let stage = calendar.stage(on: days[3].day) ?? calendar.stage(on: days[6].day)
                let plain = index == 0 ? "This week" : index == 1 ? "Next week" : "In \(index) weeks"
                let dates = "\(days[0].day.text(.short)) – \(days[6].day.text(.short))"
                return Week(
                    id: days[0].id, title: stage.map(\.fullText) ?? plain,
                    detail: [dates, PlanCalendar.progress(of: days)].compactMap(\.self).joined(separator: " · "), days: days
                )
            }
        }
    }

    /// The date, then a card for each workout. Rest is one quiet line.
    private func row(_ day: PlanCalendar.Day) -> some View {
        let isToday = day.day == LocalDay(.now, in: .current)
        return HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Text(Weekday.letter(day.day.weekday)).font(.flexCaption).foregroundStyle(Theme.textSecondary)
                Text(day.day.number(style: .day))
                    .font(.flexHeadline)
                    .foregroundStyle(isToday ? Theme.onAccent : Theme.text)
                    .frame(width: 34, height: 34)
                    .background(isToday ? Theme.accent : .clear, in: .circle)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            VStack(alignment: .leading, spacing: 8) {
                if day.isTarget { Label("Target date", systemImage: "flag.fill").foregroundStyle(Theme.accentText).frame(minHeight: 34) }
                if day.items.isEmpty { quiet("Rest") }
                ForEach(day.items) { item in
                    if item.kind == .activeRest { quiet(item.name) } else { card(item) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isToday ? "Today, \(day.day.text(.short))" : day.day.text(.short))
        .accessibilityValue(day.text)
    }

    private func quiet(_ text: String) -> some View {
        Text(text).foregroundStyle(Theme.textSecondary).frame(minHeight: 48)
    }

    private func card(_ item: PlanCalendar.Item) -> some View {
        HStack(spacing: 12) {
            Image(systemName: item.symbol).foregroundStyle(Theme.textSecondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.flexHeadline).foregroundStyle(Theme.text)
                if let kind = item.kindTitle { Text(kind).font(.flexFootnote).foregroundStyle(Theme.textSecondary) }
            }
            Spacer(minLength: 0)
            if item.mark == .done { Image(systemName: "checkmark").foregroundStyle(Theme.accentText) }
        }
        .card()
    }
}
