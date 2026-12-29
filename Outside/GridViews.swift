import FlexCore
import SwiftUI

/// The file that the app writes for its Home Screen grid (rule 10). The widget
/// never opens the database.
enum GridFile {
    static let widget = "FLEXGrid"

    /// Nil when FLEX is not signed, as in some simulator builds.
    private static var file: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.dominicdawes.flex")?.appending(path: "grid.json")
    }

    static func read() -> GridSnapshot? {
        file.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(GridSnapshot.self, from: $0) }
    }

    /// Returns whether the widget has something new to show.
    static func write(_ grid: GridSnapshot) -> Bool {
        guard let file, grid != read(), let data = try? JSONEncoder().encode(grid) else { return false }
        return (try? data.write(to: file, options: .atomic)) != nil
    }
}

/// Only the drawing, so SwiftUI skips it unless a day changes.
struct GridSquares: View {
    let grid: ActivityGrid
    let trained: Set<LocalDay>
    var gap: CGFloat = 4

    var body: some View {
        Canvas { context, size in
            let pitch = (size.height + gap) / 7, side = pitch - gap, corner = side * 0.23
            var done = Path(), empty = Path(), today = Path()
            for week in 0..<grid.weeks {
                for row in 0..<7 {
                    guard let day = grid.day(week: week, row: row) else { continue }
                    let square = CGRect(x: Double(week) * pitch, y: Double(row) * pitch, width: side, height: side)
                    let path = Path(roundedRect: square, cornerRadius: corner)
                    if trained.contains(day) { done.addPath(path) } else { empty.addPath(path) }
                    if day == grid.today { today = Path(roundedRect: square.insetBy(dx: 1, dy: 1), cornerRadius: corner - 1) }
                }
            }
            context.fill(empty, with: .color(Theme.surfaceRaised))
            context.fill(done, with: .color(Theme.accentText))
            context.stroke(today, with: .color(Theme.accentText), lineWidth: side < 16 ? 1.5 : 2)
        }
    }
}

/// The medium widget: as many weeks as fit, ending with this one (M9).
struct GridWidgetView: View {
    let snapshot: GridSnapshot
    let today: LocalDay

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("FLEX").font(.custom("InstrumentSans-Medium", fixedSize: 13)).foregroundStyle(Theme.textSecondary)
                Spacer()
                Text("\(count) this week").font(.custom("InstrumentSans-Medium", fixedSize: 13)).foregroundStyle(Theme.accentText)
            }
            GeometryReader { room in
                let pitch = (room.size.height + 3) / 7
                let weeks = min(53, max(1, Int((room.size.width + 3) / pitch)))
                GridSquares(grid: ActivityGrid(today: today, start: snapshot.start, weeks: weeks), trained: Set(snapshot.days), gap: 3)
                    .frame(width: CGFloat(weeks) * pitch - 3)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Training grid")
        .accessibilityValue("\(count) \(count == 1 ? "day" : "days") trained this week")
    }

    private var count: Int { snapshot.thisWeek(on: today) }
}

/// The small widget: this week, one circle a day.
struct WeekWidgetView: View {
    let snapshot: GridSnapshot
    let today: LocalDay

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("This week").font(.custom("InstrumentSans-Medium", fixedSize: 13)).foregroundStyle(Theme.textSecondary)
            Spacer(minLength: 4)
            Text("\(count)").font(.custom("InstrumentSerif-Regular", fixedSize: 56)).foregroundStyle(Theme.text)
            Text(count == 1 ? "day trained" : "days trained").font(.custom("InstrumentSans-Regular", fixedSize: 13)).foregroundStyle(Theme.textSecondary)
            Spacer(minLength: 8)
            HStack(spacing: 5) {
                ForEach(0..<7, id: \.self) { step in
                    let day = first + step
                    Circle()
                        .fill(snapshot.days.contains(day) ? Theme.accentText : Theme.surfaceRaised)
                        .overlay { if day == today { Circle().strokeBorder(Theme.accentText, lineWidth: 1.5) } }
                }
            }
            .frame(height: 13)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("This week")
        .accessibilityValue("\(count) \(count == 1 ? "day" : "days") trained")
    }

    private var first: LocalDay { today.weekStart(firstWeekday: snapshot.start.weekday) }
    private var count: Int { snapshot.thisWeek(on: today) }
}
