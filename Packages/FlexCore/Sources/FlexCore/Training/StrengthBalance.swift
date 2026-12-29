import Foundation

/// How one lift compares with another, or with body weight, against a published target (S42).
public struct BalanceRow: Equatable, Identifiable, Sendable {
    public enum Verdict: Equatable, Sendable { case below, near, above }

    public var name: String
    /// Percent of the reference.
    public var target: Double
    public var actual: Double
    /// The estimated max that meets the target.
    public var targetKilograms: Double
    /// Such as "100% for 6 reps". Nil for a plain ratio.
    public var note: String?
    public var id: String { name }

    /// Within a twentieth is as good as on it. Estimated maxes are no more exact.
    public var verdict: Verdict { actual < target * 0.95 ? .below : actual > target * 1.05 ? .above : .near }
}

public struct BalanceTable: Equatable, Identifiable, Sendable {
    public var title: String
    /// Whose numbers these are.
    public var source: String
    public var link: String
    /// "Back squat" or "body weight"
    public var reference: String
    public var referenceKilograms: Double
    public var rows: [BalanceRow]
    public var id: String { title }
}

public enum StrengthBalance {
    private struct Lift {
        let name: String
        let percent: Double
        var reps: Int?
    }

    private struct Source {
        let title: String, source: String, link: String
        /// Library names, the best one first. Nil compares with body weight.
        let reference: (title: String, names: [String])?
        let lifts: [Lift]
    }

    // Dips and pull-ups are left out: their ratios count body weight, and a log
    // only has the weight that was added.
    private static let sources: [Source] = {
        let ratios = "https://t-nation.com/t/know-your-ratios-destroy-weaknesses/282078"
        return [
            Source(
                title: "Lower body", source: "Christian Thibaudeau", link: ratios, reference: ("Back squat", ["Barbell Full Squat", "Barbell Squat"]),
                lifts: [
                    Lift(name: "Front Barbell Squat", percent: 85), Lift(name: "Barbell Deadlift", percent: 120), Lift(name: "Clean Deadlift", percent: 100),
                    Lift(name: "Snatch Deadlift", percent: 90), Lift(name: "Barbell Bench Press - Medium Grip", percent: 75),
                ]
            ),
            Source(
                title: "Upper body", source: "Christian Thibaudeau", link: ratios, reference: ("Bench press", ["Barbell Bench Press - Medium Grip"]),
                lifts: [
                    Lift(name: "Close-Grip Barbell Bench Press", percent: 90), Lift(name: "Push Press", percent: 85),
                    Lift(name: "Barbell Incline Bench Press - Medium Grip", percent: 80), Lift(name: "Standing Military Press", percent: 60),
                    Lift(name: "Preacher Curl", percent: 40), Lift(name: "Reverse Barbell Curl", percent: 35),
                ]
            ),
            Source(
                title: "Arms and pressing", source: "Charles Poliquin, as quoted by Georgia Strength",
                link: "https://georgiastrength.blogspot.com/2011/03/structural-balance.html", reference: ("Close-grip bench press", ["Close-Grip Barbell Bench Press"]),
                lifts: [
                    Lift(name: "Barbell Incline Bench Press - Medium Grip", percent: 83), Lift(name: "Preacher Curl", percent: 46), Lift(name: "Reverse Barbell Curl", percent: 30),
                ]
            ),
            Source(
                title: "ATG standards", source: "Ben Patrick, ATG", link: "https://kneesovertoesguy.substack.com/p/my-23-physical-standards", reference: nil,
                lifts: [
                    Lift(name: "Barbell Full Squat", percent: 100, reps: 6), Lift(name: "Romanian Deadlift", percent: 100, reps: 12),
                    Lift(name: "Split Squat with Dumbbells", percent: 50, reps: 8), Lift(name: "Incline Dumbbell Press", percent: 75, reps: 8),
                    Lift(name: "Dumbbell Shoulder Press", percent: 50, reps: 10),
                ]
            ),
        ]
    }()

    /// Every exercise the tables name, so a test can check that the library has them.
    static var names: Set<String> { Set(sources.flatMap { $0.lifts.map(\.name) + ($0.reference?.names ?? []) }) }

    /// Only tables with a reference and at least one lift to compare.
    public static func tables(_ lifts: [LiftBest], bodyWeight: Weight?) -> [BalanceTable] {
        let best = Dictionary(lifts.map { ($0.name, $0.kilograms) }) { max($0, $1) }
        return sources.compactMap { source in
            let title: String, base: Double
            if let reference = source.reference {
                guard let kilograms = reference.names.compactMap({ best[$0] }).max() else { return nil }
                (title, base) = (reference.title, kilograms)
            } else {
                guard let bodyWeight, bodyWeight.kilograms > 0 else { return nil }
                (title, base) = ("body weight", bodyWeight.kilograms)
            }
            let rows = source.lifts.compactMap { lift -> BalanceRow? in
                guard let kilograms = best[lift.name] else { return nil }
                // A target for several reps becomes the max it stands for.
                let target = lift.percent * (lift.reps.map { $0 == 1 ? 1 : 1 + Double($0) / 30 } ?? 1)
                return BalanceRow(
                    name: lift.name, target: target, actual: kilograms / base * 100, targetKilograms: base * target / 100,
                    note: lift.reps.map { "\(Int(lift.percent))% for \($0) reps" }
                )
            }
            return rows.isEmpty ? nil : BalanceTable(title: source.title, source: source.source, link: source.link, reference: title, referenceKilograms: base, rows: rows)
        }
    }
}
