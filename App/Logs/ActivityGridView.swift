import FlexCore
import SwiftUI

/// Training days, one square a day (S15). It turns in blocks of 13 weeks, never
/// halfway, so that a count can match what is on screen. Tap a trained day to open it.
struct ActivityGridView: View {
    let today: LocalDay
    let start: WeekStart
    let trained: Set<LocalDay>
    let blocks: Int
    /// 0 is the newest block.
    @Binding var block: Int
    let onOpen: (LocalDay) -> Void
    @State private var width: CGFloat = 304

    /// One square with its gap. The weeks fill the width.
    private var pitch: CGFloat { width / CGFloat(ActivityGrid.block) }

    private var shown: ActivityGrid { ActivityGrid(today: today, start: start, weeks: ActivityGrid.block, blocksBack: block) }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(0..<7, id: \.self) { row in
                    // Every other day, as on GitHub. All seven would touch.
                    Text(row % 2 == 0 ? Weekday.letter((today.weekStart(firstWeekday: start.weekday) + row).weekday) : "").frame(height: pitch)
                }
            }
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach((0..<blocks).reversed(), id: \.self) { back in
                        ActivityBlock(grid: ActivityGrid(today: today, start: start, weeks: ActivityGrid.block, blocksBack: back), trained: trained, pitch: pitch, onOpen: onOpen)
                            .containerRelativeFrame(.horizontal)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: Binding(get: { block }, set: { if let back = $0 { block = back } }))
            .defaultScrollAnchor(.trailing)
            .scrollIndicators(.hidden)
            .frame(height: pitch * 7 + 22)
            // One element for the block on screen. The ones beside it exist too, and must not be read.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Activity grid")
            .accessibilityValue("\(shown.trained(trained)) of \(shown.dayCount) days trained, \(shown.dates). Every workout is in the list below.")
            .accessibilityAdjustableAction { block = min(blocks - 1, max(0, block + ($0 == .increment ? -1 : 1))) }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { if $0 > 0 { width = $0 } }
        }
        .font(.flexCaption)
        .foregroundStyle(Theme.textSecondary)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

private struct ActivityBlock: View {
    let grid: ActivityGrid
    let trained: Set<LocalDay>
    let pitch: CGFloat
    let onOpen: (LocalDay) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ZStack(alignment: .topLeading) {
                Color.clear.frame(height: 18)
                if grid.months.first.map({ $0.week > 1 }) ?? true { Text(grid.first.text(.month)).fixedSize() }
                ForEach(grid.months, id: \.week) { month in
                    // One that starts in the last week stays inside.
                    Text(month.day.text(.month)).fixedSize().offset(x: min(CGFloat(month.week), CGFloat(grid.weeks) - 1.2) * pitch)
                }
            }
            GridSquares(grid: grid, trained: trained)
                .frame(width: pitch * CGFloat(grid.weeks) - 4, height: pitch * 7 - 4)
                .frame(width: pitch * CGFloat(grid.weeks), height: pitch * 7, alignment: .topLeading)
                .contentShape(.rect)
                .gesture(SpatialTapGesture().onEnded { tap in
                    guard let day = grid.day(atX: tap.location.x, y: tap.location.y, pitch: pitch), trained.contains(day) else { return }
                    onOpen(day)
                })
        }
    }
}

extension ActivityGrid {
    /// "Oct 4 – Dec 31, 2026"
    var dates: String {
        (first.utcDate..<last.utcDate).formatted(Date.IntervalFormatStyle(timeZone: .gmt).month(.abbreviated).day().year())
    }
}

extension LocalDay {
    enum TextStyle { case short, long, month }

    /// "Mon, Dec 28", "December 28, 2026" or "Dec". The day never shifts with the time zone.
    func text(_ style: TextStyle) -> String {
        var format = Date.FormatStyle(timeZone: .gmt)
        switch style {
        case .short: format = format.weekday(.abbreviated).month(.abbreviated).day()
        case .long: format = format.month(.wide).day().year()
        case .month: format = format.month(.abbreviated)
        }
        return utcDate.formatted(format)
    }
}
