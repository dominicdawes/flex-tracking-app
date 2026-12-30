import FlexCore
import PhotosUI
import SwiftUI

/// "Post to story": the camera at once, then the picture with the looks to swipe.
/// Nothing shows before the camera, because an empty story looks like a mistake.
struct StoryFlow: View {
    private enum Step {
        /// Black, for as long as iOS asks whether FLEX may use the camera.
        case asking
        case camera
        case share(ShareView.Start)
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let card: ShareCard
    /// What closing the camera without a picture does: go back, or share the numbers alone.
    let closesWithCamera: Bool
    @State private var step: Step
    @State private var isOpening = false

    init(card: ShareCard, closesWithCamera: Bool) {
        (self.card, self.closesWithCamera) = (card, closesWithCamera)
        // Without a camera, or after a no to it, a photo from the library still works.
        _step = State(initialValue: StoryCameras.isAvailable && StoryCameras.mayAsk ? .asking : .share(.init()))
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            switch step {
            case .asking: EmptyView()
            case .camera: StoryCameraView(onDone: finish).transition(.opacity)
            case .share(let start): ShareView(card: card, start: start).transition(.opacity)
            }
        }
        .task {
            guard case .asking = step else { return }
            step = await StoryCameras.isAllowed() ? .camera : .share(.init(error: CameraPicker.notAllowed))
        }
    }

    /// The camera stays until its picture is ready, so the Share screen never shows without it.
    private func finish(_ result: StoryCameraView.Result) {
        guard !isOpening else { return }
        isOpening = true
        Task {
            switch result {
            case .shot(let shot): show(.init(shot: shot, photo: await shot.picture()))
            case .library(let item):
                let photo = await SharePicture.load(item)
                show(.init(photo: photo, error: photo == nil ? SharePicture.unreadable : nil))
            case .closed: if closesWithCamera { dismiss() } else { show(.init()) }
            }
        }
    }

    private func show(_ start: ShareView.Start) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { step = .share(start) }
    }
}
