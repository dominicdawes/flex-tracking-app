import FlexCore
import SwiftUI

/// The user's best lifts next to published ratios (S42).
struct BalancePage: View {
    @Environment(AppModel.self) private var model
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    let lifts: [LiftBest]
    @State private var tables: [BalanceTable] = []

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                Text("Coaches use ratios like these to pick what to work on next. Bodies differ, so read them as a hint. Every number is your best estimated max.")
                    .font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                if tables.isEmpty {
                    Text("Log a squat or bench press and one more barbell lift to compare them.").foregroundStyle(Theme.text).card()
                }
                ForEach(tables) { table($0) }
            }
            .padding(16)
        }
        .tabBarRoom()
        .background(ScreenBackground())
        .navigationTitle("Strength balance")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: model.bodyWeight?.weight, initial: true) { _, weight in tables = StrengthBalance.tables(lifts, bodyWeight: weight) }
    }

    private func table(_ table: BalanceTable) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(table.title).font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                Text("Compared with \(table.reference.lowercased()), \(unit.text(kilograms: table.referenceKilograms))").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
            }
            ForEach(table.rows) { row($0) }
            if let link = URL(string: table.link) {
                Link(destination: link) { Text("Targets: \(table.source)").multilineTextAlignment(.leading).frame(minHeight: 44) }
                    .font(.flexFootnote).foregroundStyle(Theme.accentText)
                    .accessibilityHint("Opens the source in Safari")
            }
        }
        .card()
    }

    private func row(_ row: BalanceRow) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(row.name).foregroundStyle(Theme.text)
                Spacer(minLength: 0)
                Text("\(Int(row.actual.rounded()))%").font(.flexTitle).monospacedDigit().foregroundStyle(Theme.text)
            }
            BalanceBar(row: row)
            Text(line(row)).font(.flexFootnote).foregroundStyle(row.verdict == .below ? Theme.text : Theme.textSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.name)
        .accessibilityValue("\(Int(row.actual.rounded())) percent. \(line(row))")
    }

    private func line(_ row: BalanceRow) -> String {
        let verdict = switch row.verdict {
        case .below: "Below the target of"
        case .near: "Around the target of"
        case .above: "Above the target of"
        }
        let percent = row.note ?? "\(row.target.formatted(.number.precision(.fractionLength(0...1))))%"
        return "\(verdict) \(percent), a max of about \(unit.text(kilograms: row.targetKilograms))"
    }
}

/// The bar ends at 150% of the target, so the mark is at the same place in every row.
private struct BalanceBar: View {
    let row: BalanceRow

    var body: some View {
        GeometryReader { space in
            let width = space.size.width, share = min(row.actual / (row.target * 1.5), 1), mark = width / 1.5
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.surfaceRaised)
                Capsule().fill(row.verdict == .below ? Theme.textSecondary : Theme.accent).frame(width: max(8, width * share))
                Rectangle().fill(Theme.text).frame(width: 2, height: 16).offset(x: mark - 1)
            }
        }
        .frame(height: 16)
        .accessibilityHidden(true)
    }
}
