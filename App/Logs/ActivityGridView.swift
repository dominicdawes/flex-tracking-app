import FlexCore
import SwiftUI

/// The last year of training, one square a day (S15). Tap a trained day to open it.
struct ActivityGridView: View {
    let grid: ActivityGrid
    let trained: Set<LocalDay>
    let onOpen: (LocalDay) -> Void
    @ScaledMetric private var scaled: CGFloat = 26

    /// One square with its gap.
    private var pitch: CGFloat { min(scaled, 38) }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(0..<7, id: \.self) { row in
                    // Every other day, as on GitHub. All seven would touch.
                    Text(row % 2 == 0 ? Weekday.letter((grid.first + row).weekday) : "").frame(height: pitch)
                }
            }
            ScrollView(.horizontal) {
                VStack(alignment: .leading, spacing: 4) {
                    months
                    squares
                }
            }
            .defaultScrollAnchor(.trailing)
            .scrollIndicators(.hidden)
        }
        .font(.flexCaption)
        .foregroundStyle(Theme.textSecondary)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private var months: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.frame(width: pitch * CGFloat(grid.weeks), height: 18)
            ForEach(grid.months, id: \.week) { month in
                Text(month.day.text(.month)).fixedSize().offset(x: CGFloat(month.week) * pitch)
            }
        }
        .accessibilityHidden(true)
    }

    private var squares: some View {
        GridSquares(grid: grid, trained: trained)
            .frame(width: pitch * CGFloat(grid.weeks) - 4, height: pitch * 7 - 4)
            .frame(width: pitch * CGFloat(grid.weeks), height: pitch * 7, alignment: .topLeading)
            .contentShape(.rect)
            .gesture(SpatialTapGesture().onEnded { tap in
                guard let day = grid.day(atX: tap.location.x, y: tap.location.y, pitch: pitch), trained.contains(day) else { return }
                onOpen(day)
            })
            .accessibilityElement()
            .accessibilityLabel("Activity grid")
            .accessibilityValue("\(count) \(count == 1 ? "day" : "days") trained in the last 12 months. Every workout is in the list below.")
    }

    private var count: Int { trained.filter { $0 >= grid.first }.count }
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
