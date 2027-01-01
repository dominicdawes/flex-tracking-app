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
            PageIcon(symbol: isOn ? "heart.fill" : "heart", color: isOn ? Theme.strainOver : Theme.text)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Favorite \(workout.name)")
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isOn)
        .errorAlert($error)
    }
}

/// A round glass button on a page's picture, as large as the ones in the bar above it.
struct PageIcon: View {
    let symbol: String
    var color = Theme.text

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 20))
            .foregroundStyle(color)
            .frame(width: 44, height: 44)
            .contentShape(.circle)
            .glassEffect(.regular.interactive(), in: .circle)
    }
}
