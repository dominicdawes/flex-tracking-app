import FlexCore
import SwiftUI

extension PlanCalendar.Mark {
    var title: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .done: Theme.accentText
        case .planned: Theme.textSecondary
        case .rest: Theme.border
        }
    }
}

extension PlanCalendar.Item {
    /// "Lifting"
    var kindTitle: String? {
        type?.title
    }

    /// Finished work without a saved workout has no type.
    var symbol: String {
        switch kind {
        case .activeRest: WorkoutType.activeRestSymbol
        case .session, .workout: (type ?? .lifting).symbol
        }
    }
}

/// The outline of a day. Two sessions of a different kind split it in half.
private struct DayOutline<S: InsettableShape>: View {
    let marks: [PlanCalendar.Mark]
    let shape: S

    var body: some View {
        if marks.count == 2 {
            ZStack {
                outline(marks[0]).mask { Rectangle().scaleEffect(y: 0.5, anchor: .top) }
                outline(marks[1]).mask { Rectangle().scaleEffect(y: 0.5, anchor: .bottom) }
            }
        } else {
            outline(marks.first ?? .rest)
        }
    }

    private func outline(_ mark: PlanCalendar.Mark) -> some View {
        shape.strokeBorder(mark.color, style: StrokeStyle(lineWidth: mark == .rest ? 1 : 2, dash: mark == .planned ? [4, 3] : []))
    }
}

/// Seven upright capsules, one for each day of a week (S54).
struct WeekStrip: View {
    let days: [PlanCalendar.Day]
    let today: LocalDay
    let selected: LocalDay
    let onPick: (LocalDay) -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row
            ScrollView(.horizontal) { row }.scrollIndicators(.hidden)
        }
    }

    private var row: some View {
        HStack(spacing: 4) {
            ForEach(days) { day in
                Button { onPick(day.day) } label: { capsule(day) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(Weekday.name(day.day.weekday)) \(day.day.number(style: .day))")
                    .accessibilityValue(day.text)
                    .accessibilityAddTraits(day.day == selected ? .isSelected : [])
            }
        }
    }

    private func capsule(_ day: PlanCalendar.Day) -> some View {
        let isToday = day.day == today
        return VStack(spacing: 4) {
            Text(Weekday.letter(day.day.weekday)).font(.flexCaption).foregroundStyle(isToday ? Theme.onAccent : Theme.textSecondary)
            Text(day.day.number(style: .day)).font(.flexHeadline).foregroundStyle(isToday ? Theme.onAccent : Theme.text)
            Image(systemName: "checkmark").font(.system(size: 11, weight: .medium))
                .foregroundStyle(isToday ? Theme.onAccent : Theme.accentText)
                .opacity(day.marks.contains(.done) ? 1 : 0)
        }
        .fixedSize()
        .padding(.vertical, 10)
        .frame(minWidth: 44, maxWidth: .infinity)
        .background(isToday ? Theme.accent : day.day == selected ? Theme.surfaceSelected : .clear, in: .capsule)
        .overlay { DayOutline(marks: day.marks, shape: .capsule) }
        .overlay { if isToday && day.day == selected { Capsule().inset(by: 4).strokeBorder(Theme.onAccent, lineWidth: 1.5) } }
        .contentShape(.capsule)
    }
}

/// One month with the same marks, and an icon for the kind of workout (S54).
struct MonthView: View {
    let grid: MonthGrid
    let calendar: PlanCalendar
    let selected: LocalDay?
    /// Pictures the user shared of a day's workout. Only Logs has them (C16).
    var stories: [LocalDay: UIImage] = [:]
    let onPick: (LocalDay) -> Void

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                ForEach(grid.days.prefix(7), id: \.self) { day in
                    Text(Weekday.letter(day.weekday)).font(.flexCaption).foregroundStyle(Theme.textSecondary).frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(grid.days, id: \.self) { day in
                    if grid.contains(day) { cell(calendar.day(day)) } else { Color.clear.frame(height: 52).accessibilityHidden(true) }
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func cell(_ day: PlanCalendar.Day) -> some View {
        let isToday = day.day == calendar.today, story = stories[day.day]
        let fill = isToday && story == nil // a picture takes the place of today's color, and then its outline is thicker
        return Button { onPick(day.day) } label: {
            VStack(spacing: 3) {
                Text(day.day.number(style: .day)).font(.flexSubheadline).foregroundStyle(story != nil ? .white : fill ? Theme.onAccent : Theme.text)
                Image(systemName: day.isTarget ? "flag.fill" : day.items.first?.symbol ?? "circle")
                    .font(.system(size: 11))
                    .foregroundStyle(story != nil ? .white : fill ? Theme.onAccent : day.marks.first?.color ?? Theme.border)
                    .opacity(day.items.isEmpty && !day.isTarget ? 0 : 1)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .shadow(color: .black.opacity(story == nil ? 0 : 0.8), radius: 2)
            .background {
                if let story {
                    Image(uiImage: story).resizable().scaledToFill().overlay(.black.opacity(0.35))
                } else {
                    fill ? Theme.accent : day.day == selected ? Theme.surfaceSelected : .clear
                }
            }
            .clipShape(.rect(cornerRadius: 12))
            .overlay { DayOutline(marks: day.marks, shape: .rect(cornerRadius: 12)) }
            .overlay { if isToday, story != nil { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.accent, lineWidth: 4) } }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(Weekday.name(day.day.weekday)) \(day.day.number(style: .day))")
        .accessibilityValue(story == nil ? day.text : "\(day.text), with your story")
        .accessibilityAddTraits(day.day == selected ? .isSelected : [])
    }
}

/// What the outlines mean.
struct CalendarKey: View {
    var body: some View {
        HStack(spacing: 16) {
            ForEach([PlanCalendar.Mark.done, .planned, .rest], id: \.self) { mark in
                HStack(spacing: 6) {
                    DayOutline(marks: [mark], shape: .capsule).frame(width: 12, height: 18)
                    Text(mark.title)
                }
            }
        }
        .font(.flexFootnote)
        .foregroundStyle(Theme.textSecondary)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityHidden(true) // every day says its own state
    }
}

/// Left and right buttons around a month or week title.
struct PageButtons: View {
    let title: String
    let unit: String
    /// Nothing before this page, or nothing after it.
    var isFirst = false
    var isLast = false
    let onMove: (Int) -> Void

    var body: some View {
        HStack {
            button("chevron.left", "Previous \(unit)", -1).disabled(isFirst).opacity(isFirst ? 0.3 : 1)
            Text(title).font(.flexHeadline).foregroundStyle(Theme.text).frame(maxWidth: .infinity).accessibilityAddTraits(.isHeader)
            button("chevron.right", "Next \(unit)", 1).disabled(isLast).opacity(isLast ? 0.3 : 1)
        }
    }

    private func button(_ symbol: String, _ label: String, _ change: Int) -> some View {
        Button { onMove(change) } label: {
            Image(systemName: symbol).foregroundStyle(Theme.accentText).frame(width: 44, height: 44).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

extension View {
    /// A sideways swipe turns the page. Scrolling up and down still works.
    func swipesPages(_ onMove: @escaping (Int) -> Void) -> some View {
        simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { drag in
            guard abs(drag.translation.width) > 60, abs(drag.translation.width) > 2 * abs(drag.translation.height) else { return }
            onMove(drag.translation.width < 0 ? 1 : -1)
        })
    }
}

extension LocalDay {
    enum NumberStyle { case day, month }

    /// "28" or "December 2026"
    func number(style: NumberStyle) -> String {
        let format = Date.FormatStyle(timeZone: .gmt)
        return utcDate.formatted(style == .day ? format.day() : format.month(.wide).year())
    }
}
