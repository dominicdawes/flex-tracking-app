import Foundation
import Testing
@testable import FlexCore

private func bothSides(_ sex: Sex) -> [BodyDot] { BodySide.allCases.flatMap { BodyMap.dots(for: $0, sex, .low) } }

@Test(arguments: Sex.allCases)
func everyMuscleIsOnTheBody(sex: Sex) {
    let shown = Set(bothSides(sex).compactMap(\.muscle))
    #expect(shown == Set(Muscle.allCases))
}

@Test(arguments: Sex.allCases)
func everyPartIsOnTheBodyInItsMuscle(sex: Sex) {
    let dots = bothSides(sex)
    for part in MusclePart.allCases {
        #expect(dots.count { $0.part == part } >= 6, "\(part) is too small to see")
    }
    #expect(dots.allSatisfy { $0.part == nil ? $0.muscle?.parts.isEmpty != false : $0.part?.muscle == $0.muscle })
    // Upper is above lower, and inner is nearer the middle than outer.
    func mean(_ part: MusclePart, _ value: (BodyDot) -> Double) -> Double {
        let found = dots.filter { $0.part == part }
        return found.map(value).reduce(0, +) / Double(found.count)
    }
    for (upper, lower) in [(MusclePart.upperAbs, MusclePart.lowerAbs), (.upperChest, .middleChest), (.middleChest, .lowerChest), (.upperGlutes, .lowerGlutes), (.upperCalves, .lowerCalves), (.upperTraps, .lowerTraps)] {
        #expect(mean(upper, \.y) < mean(lower, \.y))
    }
    for (inner, outer) in [(MusclePart.innerQuads, MusclePart.outerQuads), (.frontDelts, .sideDelts), (.innerHamstrings, .outerHamstrings)] {
        #expect(mean(inner) { abs($0.x - BodyMap.width / 2) } < mean(outer) { abs($0.x - BodyMap.width / 2) })
    }
}

@Test(arguments: BodySide.allCases, Sex.allCases)
func bodyIsSymmetricAndInsideItsFrame(side: BodySide, sex: Sex) {
    let dots = BodyMap.dots(for: side, sex, .low)
    #expect(dots.allSatisfy { (0...BodyMap.width).contains($0.x) && (0...1).contains($0.y) })
    func key(_ x: Double, _ dot: BodyDot) -> String { "\(Int((x * 10_000).rounded())) \(dot.y) \(String(describing: dot.muscle))" }
    #expect(Set(dots.map { key($0.x, $0) }) == Set(dots.map { key(BodyMap.width - $0.x, $0) }))
}

@Test func theAbsHaveLines() {
    let middle = BodyMap.width / 2
    func abs(_ sex: Sex) -> [BodyDot] { BodyMap.dots(for: .front, sex, .low).filter { $0.muscle == .abdominals } }
    /// Rows with a dot on the midline.
    func center(_ sex: Sex) -> [Double] { abs(sex).filter { Swift.abs($0.x - middle) < BodyMap.Density.low.spacing / 2 }.map(\.y) }
    let rows = Set(abs(.male).filter { $0.part != .obliques }.map { Int($0.y / BodyMap.Density.low.spacing) })
    #expect(center(.male).isEmpty && rows.max()! - rows.min()! + 1 - rows.count == 3, "A midline and three rows")
    #expect(!center(.female).isEmpty && center(.female).allSatisfy { $0 > 0.37 }, "Her midline ends at the navel")
    // The soft line on each side is made of the body's tiny dots.
    let waist = BodyMap.dots(for: .front, .female, .low).filter { Swift.abs($0.y - 0.35) < BodyMap.Density.low.spacing / 2 }
    #expect(waist.contains { $0.muscle == nil && Swift.abs(Swift.abs($0.x - middle) - 0.038) < 0.006 })
    #expect(DotFigure.standing(.front, .male)?.muscle(atX: middle, y: 0.34) == .abdominals, "A tap on a line still counts")
}

@Test(arguments: Sex.allCases)
func tapsFindMuscles(sex: Sex) {
    let middle = BodyMap.width / 2
    #expect(DotFigure.standing(.front, sex)?.muscle(atX: middle + 0.05, y: 0.225) == .chest)
    #expect(DotFigure.standing(.back, sex)?.muscle(atX: middle - 0.05, y: 0.485) == .glutes)
    #expect(DotFigure.standing(.front, sex)?.muscle(atX: middle + 0.055, y: 0.445) == .hipFlexors)
    #expect(DotFigure.standing(.front, sex)?.muscle(atX: middle + 0.068, y: 0.77) == .tibialis)
    #expect(DotFigure.standing(.back, sex)?.muscle(atX: middle + 0.018, y: 0.36) == .erectorSpinae)
    #expect(DotFigure.standing(.front, sex)?.muscle(atX: middle, y: 0.05) == nil)
    #expect(DotFigure.standing(.front, sex)?.muscle(atX: 0, y: 0.9) == nil)
}

@Test func newBlocksUseTheirDefaults() {
    let tabata = Block(new: .tabata)
    #expect((tabata.rounds, tabata.workSeconds, tabata.restSeconds) == (8, 20, 10))
    #expect(Block(new: .hyrox).rounds == 8)
    #expect(Block(new: .emom).workSeconds == 60)
}

@Test(arguments: BlockType.allCases)
func blocksKeepOneTargetPerRound(type: BlockType) {
    var block = Block(new: type)
    while block.missingExercises > 0 { block.add(UUID()) }
    #expect(block.exercises.count == type.minimumExercises)
    #expect(block.exercises.allSatisfy { !$0.targets.isEmpty })
    guard type.usesRounds else { return }
    for rounds in [5, 2, 0] {
        block.setRounds(rounds)
        #expect(block.rounds == max(1, rounds))
        #expect(block.exercises.allSatisfy { $0.targets.count == block.rounds })
    }
    let ids = block.exercises.flatMap(\.targets).map(\.id)
    #expect(Set(ids).count == ids.count)
}

@Test func supersetsHoldTwoExercises() {
    var block = Block(new: .superset)
    #expect(block.missingExercises == 2)
    block.add(UUID())
    #expect(block.canAddExercise)
    block.add(UUID())
    #expect(!block.canAddExercise && block.missingExercises == 0)
}

@Test func workTimeUpdatesItsTargets() {
    var block = Block(new: .tabata)
    block.add(UUID())
    block.setWorkSeconds(30)
    #expect(block.exercises[0].summary == "8 × 30 s")
}

@Test func summariesAreShort() {
    var block = Block(new: .pyramid)
    block.add(UUID())
    #expect(block.exercises[0].summary == "12, 10, 8, 6")
    #expect(BlockExercise(exerciseId: UUID()).summary == "No sets")
}

@Test func workoutsSayWhatIsMissing() {
    var workout = Workout(name: "  ")
    #expect(workout.problem == .noName)
    workout.name = "Back"
    #expect(workout.problem == .noExercises)
    var block = Block(new: .superset)
    block.add(UUID())
    workout.blocks = [block]
    #expect(workout.problem == .needsExercises(.superset, 1))
    workout.blocks[0].add(UUID())
    #expect(workout.problem == nil)
}

@Test func alternatesShareMusclesAndPattern() {
    func make(_ name: String, _ pattern: MovementPattern?, _ muscles: [MuscleUse], archived: Bool = false) -> Exercise {
        Exercise(name: name, pattern: pattern, archivedAt: archived ? Date() : nil, muscles: muscles)
    }
    let row = make("Row", .pull, [MuscleUse(.middleBack, .primary), MuscleUse(.biceps, .secondary)])
    let library = [
        row,
        make("Wide", .pull, [MuscleUse(.middleBack, .primary)]),
        make("Close", .pull, [MuscleUse(.middleBack, .primary), MuscleUse(.biceps, .secondary)]),
        make("Push", .push, [MuscleUse(.middleBack, .primary)]),
        make("Curl", .pull, [MuscleUse(.biceps, .primary), MuscleUse(.middleBack, .secondary)]),
        make("Old", .pull, [MuscleUse(.middleBack, .primary)], archived: true),
    ]
    #expect(row.suggestedAlternates(from: library).map(\.name) == ["Close", "Wide"])
    #expect(Exercise(name: "Blank").suggestedAlternates(from: library).isEmpty)
}
