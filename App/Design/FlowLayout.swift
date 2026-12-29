import SwiftUI

/// Rows of views that wrap like words, for pills.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    /// Centers each row, instead of starting it on the left.
    var isCentered = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let width = proposal.width ?? .infinity
        let places = places(subviews, width: width)
        let used = places.map(\.maxX).max() ?? 0
        return CGSize(width: width.isFinite ? width : used, height: places.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        for (view, place) in zip(subviews, places(subviews, width: bounds.width)) {
            view.place(at: CGPoint(x: bounds.minX + place.minX, y: bounds.minY + place.minY), anchor: .topLeading, proposal: ProposedViewSize(place.size))
        }
    }

    private func places(_ subviews: Subviews, width: CGFloat) -> [CGRect] {
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        var rows: [[CGRect]] = [[]]
        for view in subviews {
            // Long words wrap inside their pill instead of leaving the screen.
            let size = view.sizeThatFits(ProposedViewSize(width: width.isFinite ? width : nil, height: nil))
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
                rows.append([])
            }
            rows[rows.count - 1].append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        guard isCentered, width.isFinite else { return rows.flatMap(\.self) }
        return rows.flatMap { row in row.map { $0.offsetBy(dx: max(0, (width - (row.last?.maxX ?? 0)) / 2), dy: 0) } }
    }
}
