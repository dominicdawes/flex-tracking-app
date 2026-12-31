import FlexCore
import Testing

@Test func everyMuscleIsInOneGroup() {
    let grouped = MuscleGroup.allCases.flatMap(\.muscles)
    #expect(grouped.count == Muscle.allCases.count)
    #expect(Set(grouped) == Set(Muscle.allCases))
    #expect(Muscle.allCases.allSatisfy { MuscleGroup($0).muscles.contains($0) })
}

@Test(arguments: Sex.allCases) func smallMapsShowTheirMuscles(_ sex: Sex) throws {
    for group in MuscleGroup.allCases {
        let frame = try #require(group.frame(sex, aspect: 1.5)), figure = try #require(DotFigure.standing(group.side, sex))
        let own = figure.dots.filter { dot in dot.muscle.map(group.mapMuscles.contains) == true }
        let shown = own.filter { frame.contains($0, margin: 0) }
        #expect(shown.count * 2 > own.count, "\(group)")
        #expect(abs(frame.width / frame.height - 1.5) < 0.001)
        #expect(frame.height < 0.5, "\(group) is too small to see")
    }
}

@Test func groupsSayWhatIsPicked() {
    var exercise = Exercise(name: "Row", muscles: [MuscleUse(.biceps, .secondary), MuscleUse(.lats, .primary), MuscleUse(.traps, .auxiliary)])
    #expect(exercise.mainGroup == .back)
    #expect(exercise.summary(of: .back) == "2 picked")
    #expect(exercise.summary(of: .arms) == "Secondary")
    #expect(exercise.summary(of: .chest) == nil)
    #expect(Exercise(name: "New").mainGroup == nil)

}

@Test func openGroupsShowTheirParts() {
    var exercise = Exercise(name: "Crunch")
    // One muscle with parts: they show before a pick. Several: only those of picked muscles.
    #expect(exercise.splitMuscles(in: .core) == [.abdominals])
    #expect(exercise.splitMuscles(in: .shoulders) == [.shoulders])
    #expect(exercise.splitMuscles(in: .legs).isEmpty)
    #expect(exercise.splitMuscles(in: .back).isEmpty) // the traps have parts, but do not stand for the back
    #expect(MuscleGroup.back.mapMuscles.contains(.lats))
    #expect(exercise.splitMuscles(in: .neck).isEmpty)
    exercise.cycle(.quadriceps)
    #expect(exercise.splitMuscles(in: .legs) == [.quadriceps])

    exercise.toggle(.lowerAbs) // picks the muscle too
    #expect(exercise.muscles.last == MuscleUse(.abdominals, .primary, parts: [.lowerAbs]))
    exercise.useWhole(.abdominals)
    exercise.useWhole(.chest)
    #expect(exercise.muscles.suffix(2) == [MuscleUse(.abdominals, .primary), MuscleUse(.chest, .primary)])
}
