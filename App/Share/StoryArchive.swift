import FlexCore
import FlexStore
import SwiftUI

/// Keeps the picture of a workout that the user shared (C16). iOS does not tell FLEX
/// what another app did with it, so handing it over counts as shared.
/// All of this happens away from the main thread.
extension AppModel {
    /// Returns false when the workout is not in the history.
    func keepStory(_ image: UIImage, of session: UUID) async throws -> Bool {
        guard let photo = await ProgressPhoto.make(from: image) else { throw SharePicture.Failure.noPicture }
        let store = store, story = StoryRecord(id: session, date: .now, thumbnail: photo.thumbnail, picture: photo.picture)
        let isKept = try await Task.detached { try store.save(story) }.value
        if isKept { storyVersion += 1 }
        return isKept
    }

    /// Tiny and ready to draw, one for each day with a shared picture.
    func storyTiles(from first: LocalDay, through last: LocalDay) async -> [LocalDay: UIImage] {
        let store = store
        return await Task.detached {
            ((try? store.storyThumbnails(from: first, through: last)) ?? [:]).compactMapValues { data in
                guard let image = UIImage(data: data) else { return nil }
                let width = 160.0 // dots, for a square of about 48 points
                return image.preparingThumbnail(of: CGSize(width: width, height: width * image.size.height / max(image.size.width, 1)))
            }
        }.value
    }

    func story(_ session: UUID) async -> KeptStory? {
        let store = store
        guard let story = await Task.detached(operation: { try? store.story(session) }).value, let image = await ProgressPhoto.image(story.picture) else { return nil }
        return KeptStory(image: image, date: story.date)
    }

    func deleteStory(_ session: UUID) async throws {
        let store = store
        try await Task.detached { try store.deleteStory(session) }.value
        storyVersion += 1
    }
}

struct KeptStory: Identifiable {
    let id = UUID()
    let image: UIImage
    let date: Date
}

/// On a finished workout's page: the picture that was shared, to look at or take away.
struct StoryCard: View {
    @Environment(AppModel.self) private var model
    @State private var asksToRemove = false
    @State private var error: String?
    let session: UUID
    let story: KeptStory
    let onOpen: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            Button(action: onOpen) {
                Image(uiImage: story.image).resizable().scaledToFill().frame(width: 72, height: 128).clipShape(.rect(cornerRadius: 12)).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Your story")
            .accessibilityHint("Shows it large")
            VStack(alignment: .leading, spacing: 4) {
                Text("Your story").font(.flexTitle).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                Text("Shared \(story.date.formatted(date: .abbreviated, time: .omitted))").font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                Button("Remove from FLEX") { asksToRemove = true }.buttonStyle(TextButtonStyle())
            }
            Spacer(minLength: 0)
        }
        .card()
        .confirmationDialog("Remove this picture from FLEX?", isPresented: $asksToRemove, titleVisibility: .visible) {
            Button("Remove picture", role: .destructive, action: remove)
        } message: {
            Text("It leaves this page and your calendar. What you posted or saved elsewhere stays.")
        }
        .errorAlert($error)
    }

    private func remove() {
        Task {
            do { try await model.deleteStory(session) } catch { self.error = error.localizedDescription }
        }
    }
}

struct StoryPage: View {
    @Environment(\.dismiss) private var dismiss
    let story: KeptStory

    var body: some View {
        NavigationStack {
            Image(uiImage: story.image)
                .resizable()
                .scaledToFit()
                .clipShape(.rect(cornerRadius: 24))
                .accessibilityLabel("Your story")
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(ScreenBackground())
                .navigationTitle(story.date.formatted(date: .abbreviated, time: .omitted))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .flexStyle()
    }
}
