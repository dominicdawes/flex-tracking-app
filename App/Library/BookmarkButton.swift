import FlexCore
import SwiftUI

/// Marks an exercise as a favorite, so the library can show only those (S61).
struct BookmarkButton: View {
    @Environment(AppModel.self) private var model
    @State private var error: String?
    let exercise: Exercise

    private var isOn: Bool { exercise.bookmarkedAt != nil }

    var body: some View {
        Button {
            do { try model.setBookmark(exercise.id, !isOn) } catch { self.error = error.localizedDescription }
        } label: {
            Image(systemName: isOn ? "bookmark.fill" : "bookmark")
                .foregroundStyle(isOn ? Theme.accentText : Theme.textSecondary)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge) // the name needs the room
        .accessibilityLabel("Bookmark \(exercise.name)")
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isOn)
        .errorAlert($error)
    }
}
