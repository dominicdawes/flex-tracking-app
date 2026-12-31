import AVFoundation
import Photos
import PhotosUI
import SwiftUI
import UIKit

/// Where a finished picture goes. The work runs away from the main thread.
enum SharePicture {
    static let scale: CGFloat = 3

    enum Failure: LocalizedError {
        case notAllowed, noPicture

        var errorDescription: String? {
            switch self {
            case .notAllowed: "FLEX may not add to your photos. You can allow it in Settings, or use Share."
            case .noPicture: "FLEX could not make the picture."
            }
        }
    }

    static let unreadable = "FLEX could not open that photo."

    /// A smaller copy, because a photo can have 48 million dots and a story shows two million.
    @MainActor
    static func load(_ item: PhotosPickerItem) async -> UIImage? {
        guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else { return nil }
        let fill = max(ShareCanvas.size.width * scale / max(image.size.width, 1), ShareCanvas.size.height * scale / max(image.size.height, 1))
        return await image.byPreparingThumbnail(ofSize: CGSize(width: image.size.width * fill, height: image.size.height * fill)) ?? image
    }

    private static var folder: URL { FileManager.default.temporaryDirectory.appending(path: "Share", directoryHint: .isDirectory) }

    /// A file, because more apps accept one than a bare picture.
    @concurrent
    static func file(_ image: UIImage) async throws -> URL {
        guard let data = image.jpegData(compressionQuality: 0.95) else { throw Failure.noPicture }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "FLEX workout.jpg")
        try data.write(to: file, options: [.atomic, .completeFileProtection])
        return file
    }

    static func clean() { try? FileManager.default.removeItem(at: folder) }

    /// Asks only to add pictures. FLEX never sees the others.
    @concurrent
    static func saveToPhotos(_ image: UIImage) async throws {
        let answer = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard answer == .authorized || answer == .limited else { throw Failure.notAllowed }
        try await PHPhotoLibrary.shared().performChanges { @Sendable in _ = PHAssetChangeRequest.creationRequestForAsset(from: image) }
    }
}

/// Instagram's own way to receive a story. It needs a free Meta app ID in
/// project.yml. Until then, Instagram is in the share sheet.
@MainActor
enum Instagram {
    private static var appId: String { Bundle.main.object(forInfoDictionaryKey: "FLEXMetaAppID") as? String ?? "" }

    private static var link: URL? { appId.isEmpty ? nil : URL(string: "instagram-stories://share?source_application=\(appId)") }

    static var isReady: Bool { link.map(UIApplication.shared.canOpenURL) ?? false }

    /// Puts the picture on the pasteboard for five minutes, as Instagram asks.
    static func prepare(_ image: UIImage) async -> URL? {
        guard let link, let data = await data(of: image) else { return nil }
        UIPasteboard.general.setItems([["com.instagram.sharedSticker.backgroundImage": data]], options: [.expirationDate: Date().addingTimeInterval(300)])
        return link
    }

    @concurrent
    private static func data(of image: UIImage) async -> Data? { image.jpegData(compressionQuality: 0.95) }
}

/// Apple's share sheet: AirDrop, Files, Mail and other apps.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    /// The user sent it somewhere, and did not just close the sheet.
    var onSent: () -> Void = {}

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
        sheet.completionWithItemsHandler = { [onSent] _, isSent, _, _ in if isSent { onSent() } }
        return sheet
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

/// The iPhone's own camera screen (S20).
struct CameraPicker: UIViewControllerRepresentable {
    static let notAllowed = "FLEX may not use the camera. You can allow it in Settings, or pick a photo instead."

    static func isAllowed() async -> Bool { await AVCaptureDevice.requestAccess(for: .video) }

    /// Nil when the user cancels.
    let onTake: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let camera = UIImagePickerController()
        camera.sourceType = .camera
        camera.delegate = context.coordinator
        return camera
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onTake: onTake) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let onTake: (UIImage?) -> Void

        init(onTake: @escaping (UIImage?) -> Void) { self.onTake = onTake }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onTake(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { onTake(nil) }
    }
}
