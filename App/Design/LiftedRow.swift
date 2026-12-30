import SwiftUI

extension View {
    /// For rows that can be dragged into another order. iOS paints its own
    /// background in a square behind a lifted row, black in dark mode. This cuts
    /// the lifted row to a rounded shape. It also sets the row's background.
    func liftsClean() -> some View { modifier(LiftedRow()) }
}

private struct LiftedRow: ViewModifier {
    /// On the screen: the part in the middle, and the whole row with its buttons.
    @State private var middle = CGRect.zero
    @State private var row = CGRect.zero

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { middle = $0 }
            .contentShape(.dragPreview, WholeRow(offset: CGPoint(x: row.minX - middle.minX, y: row.minY - middle.minY), size: row.size))
            .listRowBackground(Theme.surface.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { row = $0 })
    }
}

private struct WholeRow: Shape {
    let offset: CGPoint
    let size: CGSize

    func path(in box: CGRect) -> Path {
        guard size.width > 0 else { return Path(box) }
        let whole = CGRect(origin: CGPoint(x: box.minX + offset.x, y: box.minY + offset.y), size: size)
        return Path(roundedRect: whole, cornerRadius: min(24, size.height / 2), style: .continuous)
    }
}
