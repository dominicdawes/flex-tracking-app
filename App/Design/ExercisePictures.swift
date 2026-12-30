import FlexCore
import SwiftUI

/// The body at the start and the end of a movement, beside faint equipment (S58).
struct ExercisePictures: View {
    let art: ExerciseArt
    @Environment(\.bodySex) private var sex

    var body: some View {
        let layout = art.isWide ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        layout {
            picture("start", "Start")
            picture("stop", "Finish")
        }
        .frame(maxWidth: .infinity)
    }

    private func picture(_ end: String, _ title: String) -> some View {
        VStack(spacing: 8) {
            Image("\(sex.artPrefix)\(art.rawValue)-\(end)")
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 260)
            Text(title).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
        }
        .accessibilityElement()
        .accessibilityAddTraits(.isImage)
        .accessibilityLabel("Picture of the \(title.lowercased()) position")
    }
}
