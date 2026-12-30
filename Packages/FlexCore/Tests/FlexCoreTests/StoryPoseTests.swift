import Foundation
import Testing
@testable import FlexCore

@Test(arguments: StoryPose.allCases, BodySide.allCases)
func everyStoryFigureHasItsMuscles(pose: StoryPose, side: BodySide) throws {
    for sex in Sex.allCases {
        let figure = try #require(DotFigure.story(pose, side, sex))
        #expect(figure.dots.count > 500)
        #expect((figure.dots + figure.gear).allSatisfy { (0...figure.width).contains($0.x) && (0...figure.height).contains($0.y) })
        #expect(Set(figure.dots.compactMap(\.muscle)).contains(side == .front ? .quadriceps : .glutes))
        #expect(figure.gear.isEmpty != [.clean, .hybrid, .pilates].contains(pose))
        // The front and back fit on a story, with a few points to spare at its edges.
        #expect(figure.width * 204 <= (pose == .pilates ? 324 : 166))
    }
}

@Test func storyPoseFollowsPlainRules() {
    func pose(_ activity: Activity?, _ blocks: [BlockType] = [.straight], _ names: String...) -> StoryPose {
        StoryPose(activity: activity, blocks: blocks, exercises: names)
    }
    // Ordinary lifting, also with one warm-up or one finisher
    #expect(pose(.strength) == .statue && pose(nil, []) == .statue)
    #expect(pose(.strength, [.straight, .superset, .tabata], "Bench Press", "Leg Press", "Curl", "Running, Treadmill") == .statue)
    #expect(pose(.strength, [.straight], "Front Squat (Clean Grip)", "Triceps Pushdown - Rope Attachment") == .statue)
    // What the user called it
    #expect(pose(.pilates, [.circuit]) == .pilates && pose(.flexibility) == .stretch && pose(.recovery) == .stretch)
    #expect(pose(.running) == .sprint && pose(.hiit) == .sprint && pose(.crossTraining) == .hybrid)
    // How it runs
    #expect(pose(.strength, [.tempoSprint, .tempoSprint, .straight]) == .sprint)
    #expect(pose(.functionalStrength, [.hyrox]) == .hybrid && pose(.functionalStrength, [.circuit]) == .hybrid)
    #expect(pose(.functionalStrength, [.amrap]) == .clean && pose(.crossTraining, [.emom]) == .clean)
    // What is in it
    #expect(pose(.strength, [.straight], "Power Clean", "Back Squat", "Pull-Up") == .clean)
    #expect(pose(.strength, [.straight], "Runner's Stretch", "Child's Pose", "Plank") == .stretch)
    #expect(pose(.strength, [.straight], "Pilates Hundred", "Pilates Roll-Up", "Plank") == .pilates)
    #expect(pose(.strength, [.straight], "Sprints", "Rope Jumping", "Plank") == .sprint)
    #expect(pose(.strength, [.straight], "Rowing, Stationary", "Bench Press", "Back Squat") == .hybrid)
}

@Test func storyPoseCountsWhatWasDone() {
    let done = SessionExercise(name: "Bench Press", muscles: [], sets: [SetLog(type: .working, reps: 5, completedAt: .now)])
    let skipped = SessionExercise(name: "Power Clean", muscles: [])
    let session = Session(name: "Push", start: .now, activity: .strength, blocks: [SessionBlock(type: .straight, exercises: [done, skipped])])
    #expect(session.storyPose == .statue && ShareCard(session).pose == .statue)
    #expect(Workout(name: "", type: .pilates).storyPose == .pilates && Workout(name: "", type: .sprints).storyPose == .sprint)
}
