import FlexCore
import FlexStore
import ImageIO
import UIKit
import UniformTypeIdentifiers

/// Makes a picture small enough to keep. The copies hold nothing of the photo's
/// own data, such as where it was taken.
struct ProgressPhoto: Sendable {
    let thumbnail: Data
    let picture: Data
    /// When the photo was taken, if it says so.
    let takenAt: Date?

    @concurrent
    static func make(from data: Data) async -> ProgressPhoto? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let picture = jpeg(source, longestSide: 1600), let thumbnail = jpeg(source, longestSide: 360) else { return nil }
        let about = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let exif = about?[kCGImagePropertyExifDictionary] as? [CFString: Any]
        let taken = (exif?[kCGImagePropertyExifDateTimeOriginal] as? String).flatMap { ProgressEntry.dateTaken($0, timeZone: .current) }
        return ProgressPhoto(thumbnail: thumbnail, picture: picture, takenAt: taken)
    }

    @concurrent
    static func make(from image: UIImage) async -> ProgressPhoto? {
        guard let data = image.jpegData(compressionQuality: 0.95) else { return nil }
        return await make(from: data)
    }

    /// Ready to draw, so scrolling does not wait for it.
    @concurrent
    static func image(_ data: Data) async -> UIImage? { UIImage(data: data)?.preparingForDisplay() }

    private static func jpeg(_ source: CGImageSource, longestSide: Int) -> Data? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: longestSide,
        ]
        let data = NSMutableData()
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let file = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(file, image, [kCGImageDestinationLossyCompressionQuality: 0.75] as CFDictionary)
        return CGImageDestinationFinalize(file) ? data as Data : nil
    }
}

/// Pictures can be large, so all of this happens away from the main thread.
extension AppModel {
    func progress() async throws -> [ProgressEntry] {
        let store = store
        return try await Task.detached { try store.progressEntries() }.value
    }

    func progressPicture(_ id: UUID) async throws -> UIImage? {
        let store = store
        guard let data = try await Task.detached(operation: { try store.progressPicture(id) }).value else { return nil }
        return await ProgressPhoto.image(data)
    }

    func save(_ entry: ProgressEntry, picture: Data?) async throws {
        let store = store
        try await Task.detached { try store.save(entry, picture: picture) }.value
    }

    func deleteProgress(_ id: UUID) async throws {
        let store = store
        try await Task.detached { try store.deleteProgress(id) }.value
    }
}
