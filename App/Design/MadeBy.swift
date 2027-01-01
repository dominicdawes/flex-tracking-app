import FlexCore
import SwiftUI

/// Who made a workout or a plan, under its title (S65): the user's name, FLEX with its mark,
/// or someone who sent it. A file never says who that was.
struct MadeBy: View {
    @Environment(AppModel.self) private var model
    @ScaledMetric(relativeTo: .subheadline) private var size = 24.0
    let creator: Creator
    var isReceived = false

    var body: some View {
        let name = model.profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let maker = creator == .flex ? "FLEX team" : name.isEmpty ? "you" : name
        HStack(spacing: 8) {
            Group {
                if creator == .flex {
                    Image("icon-flex").resizable().interpolation(.high).scaledToFit().padding(size * 0.16)
                } else if isReceived {
                    Image(systemName: "person.2.fill").font(.system(size: size * 0.4))
                } else if let first = name.first {
                    Text(String(first).uppercased()).font(.system(size: size * 0.5, weight: .semibold))
                } else {
                    Image(systemName: "person.fill").font(.system(size: size * 0.45))
                }
            }
            .foregroundStyle(Theme.text)
            .frame(width: size, height: size)
            .background(Theme.surfaceRaised, in: .circle)
            Text(isReceived ? "Shared with me" : "by \(maker)")
                .font(.flexSubheadline)
                .foregroundStyle(Theme.textSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isReceived ? "Shared with me" : "Made by \(maker)")
    }
}
