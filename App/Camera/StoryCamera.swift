import AVFoundation
import FlexCore
import UIKit

/// The two cameras behind one door, so that tests and pictures work on a simulator, which has none.
@MainActor
protocol StoryCamera: AnyObject {
    var sides: Set<CameraSide> { get }
    /// Both cameras at the same time.
    var supportsBoth: Bool { get }
    /// Called when a running camera breaks down.
    var onFailure: (() -> Void)? { get set }

    /// Starts these cameras and stops the others.
    func start(_ sides: Set<CameraSide>) async throws -> CameraFeed
    func stop() async
    func zoom(_ side: CameraSide, to zoom: Double)
    /// Focuses and sets the light on a point of that camera's preview.
    func focus(_ side: CameraSide, at point: CGPoint)
    func take(_ sides: Set<CameraSide>, usesFlash: Bool) async throws -> [CameraSide: UIImage]
}

/// What a running camera shows.
struct CameraFeed {
    let previews: [CameraSide: UIView]
    /// Which cameras have a flash.
    let flashes: Set<CameraSide>
    /// The quick zooms of each camera. All of them start at 1.
    let zooms: [CameraSide: [Double]]
}

enum CameraFailure: LocalizedError {
    case noCamera, busy, noPicture

    var errorDescription: String? {
        switch self {
        case .noCamera: "FLEX could not start the camera. Close it and try again, or pick a photo."
        case .busy: "The camera is not ready. Another app may be using it."
        case .noPicture: "The picture could not be taken. Try again."
        }
    }
}

/// One tap of the shutter.
struct CameraShot: Sendable {
    var main: UIImage
    /// Inside the large one, when both cameras were on.
    var small: UIImage?
    /// Where the user put the small one.
    var place = SmallPicturePlace()

    mutating func swap() {
        guard let small else { return }
        (main, self.small) = (small, main)
    }

    /// One picture for the story, away from the main thread.
    @concurrent
    func picture() async -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = SharePicture.scale
        format.opaque = true
        let page = CGRect(x: 0, y: 0, width: CGFloat(ShareBoard.width), height: CGFloat(ShareBoard.height))
        return UIGraphicsImageRenderer(size: page.size, format: format).image { context in
            draw(main, filling: page)
            guard let small else { return }
            // Below the name of the workout, and above the numbers.
            let box = CGRect(x: place.isLeft ? 24 : page.width - 24 - 102, y: 64 + place.height * 200, width: 102, height: 136), shape = UIBezierPath(roundedRect: box, cornerRadius: 18)
            context.cgContext.saveGState()
            shape.addClip()
            draw(small, filling: box)
            context.cgContext.restoreGState()
            UIColor.black.setStroke()
            shape.lineWidth = 3
            shape.stroke()
        }
    }

    private func draw(_ image: UIImage, filling box: CGRect) {
        let scale = max(box.width / max(image.size.width, 1), box.height / max(image.size.height, 1))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        UIGraphicsGetCurrentContext()?.saveGState()
        UIBezierPath(rect: box).addClip()
        image.draw(in: CGRect(x: box.midX - size.width / 2, y: box.midY - size.height / 2, width: size.width, height: size.height))
        UIGraphicsGetCurrentContext()?.restoreGState()
    }
}

@MainActor
enum StoryCameras {
    static var isAvailable: Bool { LaunchOptions.current.usesDemoData || UIImagePickerController.isSourceTypeAvailable(.camera) }

    /// False after the user has said no. Asking again would only show an error.
    static var mayAsk: Bool { LaunchOptions.current.usesDemoData || ![.denied, .restricted].contains(AVCaptureDevice.authorizationStatus(for: .video)) }

    static func isAllowed() async -> Bool {
        if LaunchOptions.current.usesDemoData { return true }
        return await AVCaptureDevice.requestAccess(for: .video)
    }

    static func make() -> any StoryCamera { LaunchOptions.current.usesDemoData ? DrawnCamera() : DeviceCamera() }
}

/// Drawn pictures instead of a camera, for demo data and tests.
final class DrawnCamera: StoryCamera {
    let sides = Set(CameraSide.allCases)
    let supportsBoth = true
    var onFailure: (() -> Void)?

    func start(_ sides: Set<CameraSide>) async throws -> CameraFeed {
        let views = sides.map { side in
            let view = UIImageView(image: Self.picture(of: side))
            view.contentMode = .scaleAspectFill
            view.clipsToBounds = true
            return (side, view as UIView)
        }
        return CameraFeed(previews: Dictionary(uniqueKeysWithValues: views), flashes: [.back], zooms: [.front: [1, 2], .back: [0.5, 1, 2, 4]])
    }

    func stop() async {}
    func zoom(_ side: CameraSide, to zoom: Double) {}
    func focus(_ side: CameraSide, at point: CGPoint) {}

    func take(_ sides: Set<CameraSide>, usesFlash: Bool) async throws -> [CameraSide: UIImage] {
        Dictionary(uniqueKeysWithValues: sides.map { ($0, Self.picture(of: $0)) })
    }

    private static func picture(of side: CameraSide) -> UIImage {
        let size = CGSize(width: 900, height: 1200), isFront = side == .front
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let colors = isFront ? [UIColor.systemBrown, .darkGray] : [UIColor.systemTeal, .black]
            let fade = CGGradient(colorsSpace: nil, colors: colors.map(\.cgColor) as CFArray, locations: [0, 1])
            if let fade { context.cgContext.drawLinearGradient(fade, start: .zero, end: CGPoint(x: 0, y: size.height), options: []) }
            let symbol = UIImage(systemName: isFront ? "person.fill" : "dumbbell.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 320))?
                .withTintColor(.white.withAlphaComponent(0.8), renderingMode: .alwaysOriginal)
            if let symbol { symbol.draw(at: CGPoint(x: (size.width - symbol.size.width) / 2, y: (size.height - symbol.size.height) / 2)) }
        }
    }
}
