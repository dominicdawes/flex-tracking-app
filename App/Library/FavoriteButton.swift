import FlexCore
import SwiftUI

/// Marks a saved workout as a favorite, so the Workouts tab can show only those (S64).
struct FavoriteButton: View {
    @Environment(AppModel.self) private var model
    @State private var error: String?
    let workout: Workout

    private var isOn: Bool { workout.favoritedAt != nil }

    var body: some View {
        Button {
            do { try model.setFavorite(workout.id, !isOn) } catch { self.error = error.localizedDescription }
        } label: {
            Image(systemName: isOn ? "heart.fill" : "heart").foregroundStyle(isOn ? Theme.strainOver : Theme.text)
        }
        .accessibilityLabel("Favorite \(workout.name)")
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isOn)
        .errorAlert($error)
    }
}
