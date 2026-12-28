import Foundation
import Testing
@testable import FlexCore

@Test func everyMuscleIsOnTheBody() {
    let shown = Set((BodyMap.front + BodyMap.back).compactMap(\.muscle))
    #expect(shown == Set(Muscle.allCases))
}

@Test(arguments: BodySide.allCases)
func bodyIsSymmetricAndInsideItsFrame(side: BodySide) {
    let dots = BodyMap.dots(for: side)
    #expect(dots.allSatisfy { (0...BodyMap.width).contains($0.x) && (0...1).contains($0.y) })
    func key(_ x: Double, _ dot: BodyDot) -> String { "\(Int((x * 10_000).rounded())) \(dot.y) \(String(describing: dot.muscle))" }
    #expect(Set(dots.map { key($0.x, $0) }) == Set(dots.map { key(BodyMap.width - $0.x, $0) }))
}

@Test func tapsFindMuscles() {
    let middle = BodyMap.width / 2
    #expect(BodyMap.muscle(atX: middle + 0.05, y: 0.225, on: .front) == .chest)
    #expect(BodyMap.muscle(atX: middle - 0.05, y: 0.485, on: .back) == .glutes)
    #expect(BodyMap.muscle(atX: middle, y: 0.05, on: .front) == nil)
    #expect(BodyMap.muscle(atX: 0, y: 0.9, on: .front) == nil)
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
