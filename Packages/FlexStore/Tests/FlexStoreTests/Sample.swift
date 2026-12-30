import FlexCore
import Foundation
@testable import FlexStore

/// Fixed sample data that uses every table and every optional field.
enum Sample {
    static func fill(_ store: FlexStore, sessions count: Int) throws -> Archive {
        var random = Generator(state: 42)
        var archive = try store.exportArchive()
        let library = Array(archive.exercises.prefix(40))
        let gym = Gym(name: "Home Planet Fitness")
        let machine = Equipment(
            kind: .machine, brand: "Life Fitness", name: "Leg Press", baseWeight: Weight(hundredths: 5_250, unit: .kg), gymId: gym.id
        )
        let custom = Exercise(
            name: "Grant Rows", pattern: .pull, defaultEquipment: .machine,
            muscles: [MuscleUse(.lats, .primary), MuscleUse(.forearms, .auxiliary, parts: [.wristFlexors]), MuscleUse(.rotatorCuff, .auxiliary)], alternates: [library[1].id, library[0].id],
            equipmentId: machine.id
        )
        archive.exercises[0].bar = ExerciseBar(.trapBar, weight: Weight(hundredths: 5_500, unit: .lb))
        archive.exercises[1].bar = ExerciseBar(.training)
        var options = BlockOptions()
        options.order = .grouped
        options.shuffle = .everyRound
        (options.roundRestSeconds, options.warmUpSeconds) = (75, 300)
        (options.coolDownSeconds, options.startDelaySeconds) = (240, 10)
        let workout = Workout(name: "Pull", notes: "Slow", type: .circuit, activity: .rowing, gymId: gym.id, visibility: .shareable, blocks: [
            Block(type: .superset, rounds: 3, workSeconds: 40, restSeconds: 90, options: options, exercises: [
                BlockExercise(exerciseId: custom.id, equipmentId: machine.id, backupExerciseId: library[3].id, goal: "350 watts", targets: [
                    SetTarget(type: .warmUp, reps: 12, restSeconds: 45), SetTarget(type: .restPause, reps: 6), SetTarget(reps: 8, load: Weight(hundredths: 5_750, unit: .lb), rpe: 8.5),
                ]),
                BlockExercise(exerciseId: library[2].id, targets: [SetTarget(seconds: 30, meters: 402.336)]),
            ]),
            Block(),
        ])
        let routine = Routine(
            name: "PPL Adjusted", isActive: true, sourcePreset: "ppl", isAdjusted: true, details: "Six days",
            days: [RoutineDay(weekday: 2, workoutId: workout.id), RoutineDay(weekday: 5, workoutId: nil)]
        )
        let firstDay = Date(milliseconds: 1_483_300_800_000)
        archive.exercises.append(custom)
        archive.equipment = [machine]
        archive.workouts = [workout]
        archive.routines = [routine]
        archive.programs = [Program(name: "Hyrox Chicago 2027 prep", details: "Peak in June", sourcePreset: "hyrox", startDate: firstDay, targetDate: firstDay, phases: [
            ProgramPhase(type: .build, weeks: [ProgramWeek(number: 1, routineId: routine.id), ProgramWeek(number: 2)]),
            ProgramPhase(type: .peak),
        ])]
        archive.bodyWeights = [BodyWeight(date: firstDay, weight: Weight(hundredths: 18_240, unit: .lb))]
        archive.bodyFats = [BodyFat(date: firstDay, percent: 17.5)]
        archive.gyms = [gym]
        archive.gymMachines = [GymMachine(gymId: gym.id, exerciseId: custom.id, equipmentId: machine.id)]
        archive.profile = Profile(name: "Sam", height: Height(tenths: 705, unit: .inches), goals: [.getStronger, .sport],
            weightGoal: BodyWeightGoal(aim: .lose, target: Weight(hundredths: 17_500, unit: .lb), range: Weight(hundredths: 200, unit: .lb)),
            weeklyGoals: [WeeklyGoal(from: LocalDay(number: 17_167), sessions: 3), WeeklyGoal(from: LocalDay(number: 20_002), sessions: 5)], sex: .female
        )
        archive.sessions = (0..<count).map { index in
            let start = firstDay + Double(index) * 1.45 * 86_400 + Double(random.next() % 7_200_000) / 1000
            let started = Date(milliseconds: start.milliseconds)
            func at(_ seconds: Int) -> Date { Date(milliseconds: started.milliseconds + Int64(seconds) * 1000) }
            let exercises = (0..<6).map { slot in
                let exercise = library[Int(random.next() % 40)]
                return SessionExercise(
                    exerciseId: exercise.id, name: exercise.name, muscles: exercise.muscles,
                    equipmentId: slot == 0 ? machine.id : nil, equipmentName: slot == 0 ? machine.fullName : nil,
                    equipmentBaseWeight: slot == 0 ? machine.baseWeight : nil,
                    backupExerciseId: slot == 1 ? library[3].id : nil, goal: slot == 1 ? "350 watts" : "",
                    targets: slot == 0 ? [SetTarget(reps: 8)] : [], note: slot == 1 ? "Left knee ache" : "",
                    sets: (0..<4).map { set in
                        let unit: WeightUnit = random.next() % 3 == 0 ? .kg : .lb
                        let plates = Int(random.next() % 80) * 250
                        return SetLog(
                            type: set == 0 ? .warmUp : .working,
                            load: slot == 5 ? Load(Weight(hundredths: plates, unit: unit))
                                : Load(parts: LoadParts(bar: 4_500, plates: plates), unit: unit),
                            reps: 5 + Int(random.next() % 8), leftReps: slot == 4 ? 3 : nil, rpe: set == 3 ? 6 + Double(random.next() % 9) / 2 : nil,
                            restSeconds: 90, completedAt: at(slot * 600 + set * 120)
                        )
                    }
                )
            }
            return Session(
                workoutId: index % 2 == 0 ? workout.id : nil, name: "Pull", start: started, end: at(4_000),
                pauses: index % 10 == 0 ? [Pause(start: at(60), end: at(120))] : [],
                timeZone: index % 5 == 0 ? "Asia/Tokyo" : "America/New_York", owner: index % 3 == 0 ? .watch : .iPhone,
                gymId: index % 2 == 0 ? gym.id : nil, gymName: index % 2 == 0 ? gym.name : nil,
                rpe: index % 4 == 0 ? nil : 7.5, notes: index % 7 == 0 ? "Felt strong" : "",
                blocks: [
                    SessionBlock(type: .superset, rounds: 3, restSeconds: 90, options: options, exercises: Array(exercises[0..<2])),
                    SessionBlock(exercises: Array(exercises[2...])),
                ]
            )
        }
        try store.restore(archive)
        // Compare against what was put in, in the order the store returns it.
        archive.exercises = try store.exportArchive().exercises
        guard archive.exercises.contains(custom) else { throw CocoaError(.coderValueNotFound) }
        return archive
    }
}

/// SplitMix64, so the sample is the same on every run.
private struct Generator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
