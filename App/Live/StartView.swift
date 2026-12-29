import FlexCore
import SwiftUI

/// Starts today's session or a recent workout in two taps from any tab (N2).
struct StartView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var list = AppModel.StartList()
    /// Nil leaves each workout at its own gym.
    @State private var gymId: UUID?
    @State private var picksGym = false
    @State private var error: String?
    @State private var titleBottom: CGFloat = 0

    private static let ownGym = "Each workout’s own"

    private struct Reload: Equatable { let isLive: Bool, version: Int, isActive: Bool }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    DisplayTitle(lead: "Ready to", accent: "train").largeTitle(bottom: $titleBottom).padding(.bottom, 12)
                    if let live = model.running {
                        running(live)
                    } else {
                        today
                        if model.workouts.isEmpty {
                            note("Create a workout in the Workouts tab, then start it here.")
                        } else {
                            gymRow
                            section("Recent", workouts(list.recent))
                            section(list.recent.isEmpty ? "Your workouts" : "Other workouts", model.workouts.filter { !list.recent.contains($0.id) })
                        }
                    }
                }
                .padding(16)
                .headerPage()
            }
            .collapsingHeader("Train", below: titleBottom)
            .profileButton()
            .tabBarRoom()
            .background(ScreenBackground())
        }
        .sheet(isPresented: $picksGym) {
            GymPicker(gymId: $gymId, noneTitle: Self.ownGym)
        }
        .errorAlert($error)
        .task(id: Reload(isLive: model.running != nil, version: model.historyVersion, isActive: scenePhase == .active)) { list = await model.startList() }
    }

    private func running(_ live: LiveModel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("In progress").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
            Text(live.session.name).font(.flexTitle).foregroundStyle(Theme.text)
            WorkoutClock(live: live)
            Button("Continue workout") { model.showsLive = true }.buttonStyle(PrimaryButtonStyle())
        }
        .card()
    }

    // MARK: Today

    private var routine: Routine? { model.routineToday }

    @ViewBuilder
    private var today: some View {
        if let routine {
            let weekday = Calendar.current.component(.weekday, from: .now)
            let plans = routine.days.filter { $0.weekday == weekday }.compactMap(\.workoutId)
            let isDone = !plans.isEmpty && plans.allSatisfy(list.doneToday.contains)
            VStack(alignment: .leading, spacing: 12) {
                switch routine.nextUp(on: weekday, isDone: isDone) {
                case .workout(let id):
                    Text("Today · \(routine.name)").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                    if let workout = model.workout(id) {
                        WorkoutLabel(workout: workout).accessibilityElement(children: .combine)
                        Button("Start \(workout.name)") { start(workout) }.buttonStyle(PrimaryButtonStyle())
                    }
                case .rest(let isActive, let next, let day):
                    Text(isDone ? "Done for today" : isActive ? "Active rest today" : "Rest day").font(.flexTitle).foregroundStyle(Theme.text)
                    if let day, let workout = next.flatMap({ model.workout($0) }) {
                        Text("Next: \(workout.name) on \(Weekday.name(day))").foregroundStyle(Theme.textSecondary)
                        Button("Start \(workout.name) now") { start(workout) }.buttonStyle(SecondaryButtonStyle())
                    }
                }
            }
            .card()
        } else if let program = model.activeProgram {
            note("\(program.name) has nothing planned this week.")
        } else if !model.workouts.isEmpty {
            note("Make a routine active to see today’s session here.")
        }
    }

    private var gymRow: some View {
        Button { picksGym = true } label: {
            HStack {
                Text("Gym").foregroundStyle(Theme.textSecondary)
                Spacer(minLength: 0)
                Text(model.gym(gymId)?.name ?? Self.ownGym).foregroundStyle(Theme.accentText)
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Changes where you train today")
    }

    private func workouts(_ ids: [UUID]) -> [Workout] { ids.compactMap { model.workout($0) } }

    @ViewBuilder
    private func section(_ title: String, _ workouts: [Workout]) -> some View {
        if !workouts.isEmpty {
            Text(title).font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader).padding(.top, 12)
            ForEach(workouts) { workout in
                Button { start(workout) } label: {
                    HStack(spacing: 12) {
                        WorkoutLabel(workout: workout)
                        Image(systemName: "play.fill").foregroundStyle(Theme.accentText).accessibilityHidden(true)
                    }
                    .card()
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Start \(workout.name), \(workout.summary)")
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).foregroundStyle(Theme.textSecondary)
    }

    private func start(_ workout: Workout) {
        Task {
            do {
                try await model.start(workout.id, at: gymId)
                gymId = nil
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
