@preconcurrency import AVFoundation
import FlexCore
import UIKit

/// The cameras of this iPhone. Everything stays on the iPhone, and there is no sound or video.
final class DeviceCamera: StoryCamera {
    let sides: Set<CameraSide>
    let supportsBoth: Bool
    var onFailure: (() -> Void)?
    private var rig: CameraRig?
    private var angles: [NSKeyValueObservation] = []
    private var failures: Task<Void, Never>?

    init() {
        sides = Set(CameraSide.allCases.filter { CameraRig.wide($0) != nil })
        supportsBoth = AVCaptureMultiCamSession.isMultiCamSupported && sides.count == 2
    }

    func start(_ sides: Set<CameraSide>) async throws -> CameraFeed {
        // Every lens at once is the best, but can be too much for two cameras together.
        do { return try await start(sides, usesAllLenses: true) } catch { return try await start(sides, usesAllLenses: false) }
    }

    private func start(_ sides: Set<CameraSide>, usesAllLenses: Bool) async throws -> CameraFeed {
        await stop()
        guard let rig = CameraRig(sides: sides, usesAllLenses: usesAllLenses) else { throw CameraFailure.noCamera }
        let views = Dictionary(uniqueKeysWithValues: sides.map { ($0, PreviewView()) })
        for view in views.values {
            view.layer.setSessionWithNoConnection(rig.session)
            view.layer.videoGravity = .resizeAspectFill
        }
        self.rig = rig
        do {
            try await rig.start(showing: Screens(layers: views.mapValues(\.layer)))
        } catch {
            await stop()
            throw error
        }
        for (side, view) in views { followAngle(of: side, in: view, of: rig) }
        failures = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: AVCaptureSession.runtimeErrorNotification, object: rig.session).map({ _ in }) {
                self?.onFailure?()
            }
        }
        let abilities = await rig.abilities()
        return CameraFeed(previews: views, flashes: abilities.flashes, zooms: abilities.zooms)
    }

    func stop() async {
        angles.forEach { $0.invalidate() }
        angles = []
        failures?.cancel()
        failures = nil
        let old = rig
        rig = nil
        await old?.stop()
    }

    func zoom(_ side: CameraSide, to zoom: Double) { rig?.zoom(side, to: zoom) }

    func take(_ sides: Set<CameraSide>, usesFlash: Bool) async throws -> [CameraSide: UIImage] {
        guard let rig else { throw CameraFailure.busy }
        // The flash belongs to the back camera, and would only blind the user in a selfie.
        async let front = sides.contains(.front) ? rig.take(.front, usesFlash: usesFlash && !sides.contains(.back)) : nil
        async let back = sides.contains(.back) ? rig.take(.back, usesFlash: usesFlash) : nil
        let taken: [(CameraSide, UIImage?)] = [(.front, try await front), (.back, try await back)]
        return Dictionary(uniqueKeysWithValues: taken.compactMap { side, image in image.map { (side, $0) } })
    }

    /// Cameras are built in sideways, and not all in the same way. Apple says how to turn
    /// each picture, but only once the preview is on the screen.
    private func followAngle(of side: CameraSide, in view: PreviewView, of rig: CameraRig) {
        guard let device = rig.devices[side] else { return }
        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: view.layer)
        view.coordinator = coordinator
        view.onWindow = { [weak coordinator, weak rig] in
            if let coordinator { rig?.turn(side, to: coordinator.videoRotationAngleForHorizonLevelPreview) }
        }
        angles.append(coordinator.observe(\.videoRotationAngleForHorizonLevelPreview, options: .new) { [weak rig, weak view] _, change in
            guard let angle = change.newValue else { return }
            // Off the screen the answer is always 0, which would lay the picture on its side.
            Task { @MainActor in if view?.window != nil { rig?.turn(side, to: angle) } }
        })
        if view.window != nil { view.onWindow?() }
    }
}

/// Shows one camera.
private final class PreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    override var layer: AVCaptureVideoPreviewLayer { super.layer as! AVCaptureVideoPreviewLayer } // set right above
    var coordinator: AVCaptureDevice.RotationCoordinator?
    var onWindow: (() -> Void)?

    override func layoutSubviews() {
        super.layoutSubviews()
        if window != nil { onWindow?() }
    }
}

/// Handed to the camera's queue, which only connects them. The screen does the rest.
private struct Screens: @unchecked Sendable {
    let layers: [CameraSide: AVCaptureVideoPreviewLayer]
}

/// One session with one or two cameras. Starting takes a moment, so all of it happens
/// on a queue of its own, which also keeps two threads away from the same session.
private final class CameraRig: @unchecked Sendable {
    let session: AVCaptureSession
    let devices: [CameraSide: AVCaptureDevice]
    private let sides: Set<CameraSide>
    private let queue = DispatchQueue(label: "FLEX camera")
    private var outputs: [CameraSide: AVCapturePhotoOutput] = [:]
    private var links: [CameraSide: [AVCaptureConnection]] = [:]
    private var catchers: [Int64: PhotoCatcher] = [:]

    init?(sides: Set<CameraSide>, usesAllLenses: Bool) {
        var devices = [CameraSide: AVCaptureDevice]()
        for side in sides { devices[side] = Self.wide(side) }
        guard devices.count == sides.count else { return nil }
        if usesAllLenses, sides.contains(.back) {
            // One device made of several lenses, which changes the lens by itself while it zooms.
            let types: [AVCaptureDevice.DeviceType] = [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera]
            let found = AVCaptureDevice.DiscoverySession(deviceTypes: types, mediaType: .video, position: .back).devices
            let ordered = types.compactMap { type in found.first { $0.deviceType == type } }
            if let front = devices[.front] {
                let sets = AVCaptureDevice.DiscoverySession(deviceTypes: types + [front.deviceType], mediaType: .video, position: .unspecified).supportedMultiCamDeviceSets
                if let best = ordered.first(where: { back in sets.contains { $0.isSuperset(of: [back, front]) } }) { devices[.back] = best }
            } else if let best = ordered.first {
                devices[.back] = best
            }
        }
        self.devices = devices
        self.sides = sides
        session = sides.count > 1 ? AVCaptureMultiCamSession() : AVCaptureSession()
    }

    static func wide(_ side: CameraSide) -> AVCaptureDevice? {
        let position: AVCaptureDevice.Position = side == .front ? .front : .back
        if let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position) { return device }
        return AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInUltraWideCamera, .builtInTrueDepthCamera], mediaType: .video, position: position).devices.first
    }

    func start(showing screens: Screens) async throws {
        try await run { [self] in
            session.beginConfiguration()
            do {
                if sides.count == 1, session.canSetSessionPreset(.photo) { session.sessionPreset = .photo }
                for side in sides {
                    guard let layer = screens.layers[side] else { throw CameraFailure.noCamera }
                    try add(side, showing: layer)
                }
                session.commitConfiguration()
            } catch {
                session.commitConfiguration()
                throw error
            }
            if let both = session as? AVCaptureMultiCamSession {
                // Two cameras share what the iPhone can carry. Too much, and they do not start.
                for width: Int32 in [1440, 1280, 640] where both.hardwareCost > 1 || both.systemPressureCost > 1 {
                    session.beginConfiguration()
                    for device in devices.values { try? Self.fit(device, within: width) }
                    session.commitConfiguration()
                }
                guard both.hardwareCost <= 1 else { throw CameraFailure.busy }
            }
            // A device with a wider lens would start at 0.5.
            for side in sides { zoomNow(side, to: 1, isSmooth: false) }
            session.startRunning()
            guard session.isRunning else { throw CameraFailure.busy }
        }
    }

    private func add(_ side: CameraSide, showing layer: AVCaptureVideoPreviewLayer) throws {
        guard let device = devices[side] else { throw CameraFailure.noCamera }
        let input = try AVCaptureDeviceInput(device: device), output = AVCapturePhotoOutput()
        guard session.canAddInput(input) else { throw CameraFailure.noCamera }
        session.addInputWithNoConnections(input)
        guard session.canAddOutput(output),
              let port = input.ports(for: .video, sourceDeviceType: device.deviceType, sourceDevicePosition: device.position).first
        else { throw CameraFailure.noCamera }
        session.addOutputWithNoConnections(output)
        if sides.count > 1 { try Self.fit(device, within: 1920) }
        let picture = AVCaptureConnection(inputPorts: [port], output: output)
        let preview = AVCaptureConnection(inputPort: port, videoPreviewLayer: layer)
        for link in [picture, preview] {
            guard session.canAddConnection(link) else { throw CameraFailure.noCamera }
            session.addConnection(link)
            guard link.isVideoMirroringSupported else { continue }
            // A selfie looks as it did on the screen, like a mirror.
            link.automaticallyAdjustsVideoMirroring = false
            link.isVideoMirrored = side == .front
        }
        outputs[side] = output
        links[side] = [picture, preview]
        turnNow(side, to: 90) // upright for most cameras, until Apple's answer comes
    }

    /// The largest format for two cameras at once, in the shape of a photo when there is one.
    private static func fit(_ device: AVCaptureDevice, within width: Int32) throws {
        let formats = device.formats.filter { format in
            let size = format.formatDescription.dimensions
            return format.isMultiCamSupported && size.width <= width && format.videoSupportedFrameRateRanges.contains { $0.maxFrameRate >= 30 }
        }
        func score(_ format: AVCaptureDevice.Format) -> (Int32, Int32) {
            let size = format.formatDescription.dimensions
            return (size.width, size.height) // 4:3 is higher than 16:9 at the same width
        }
        guard let best = formats.max(by: { score($0) < score($1) }) else { return }
        try device.lockForConfiguration()
        device.activeFormat = best
        device.unlockForConfiguration()
    }

    func abilities() async -> (flashes: Set<CameraSide>, zooms: [CameraSide: [Double]]) {
        await withCheckedContinuation { done in
            queue.async { [self] in
                let flashes = Set(outputs.filter { $0.value.supportedFlashModes.contains(.on) }.keys)
                done.resume(returning: (flashes, devices.mapValues { Self.zooms(of: $0) }))
            }
        }
    }

    private static func zooms(of device: AVCaptureDevice) -> [Double] {
        // The device counts from its widest lens. People count from the main one.
        let unit = Double(device.displayVideoZoomFactorMultiplier)
        let lenses = device.virtualDeviceSwitchOverVideoZoomFactors.map(\.doubleValue) + device.activeFormat.secondaryNativeResolutionZoomFactors.map(Double.init)
        return CameraZoom.steps(
            least: Double(device.minAvailableVideoZoomFactor) * unit, most: Double(device.maxAvailableVideoZoomFactor) * unit, lenses: lenses.map { $0 * unit }
        )
    }

    func zoom(_ side: CameraSide, to zoom: Double) { queue.async { [weak self] in self?.zoomNow(side, to: zoom, isSmooth: true) } }

    private func zoomNow(_ side: CameraSide, to zoom: Double, isSmooth: Bool) {
        guard let device = devices[side], (try? device.lockForConfiguration()) != nil else { return }
        let factor = CGFloat(zoom) / max(device.displayVideoZoomFactorMultiplier, 0.01)
        let safe = min(max(factor, device.minAvailableVideoZoomFactor), device.maxAvailableVideoZoomFactor) // outside this, FLEX would crash
        if isSmooth { device.ramp(toVideoZoomFactor: safe, withRate: 16) } else { device.videoZoomFactor = safe }
        device.unlockForConfiguration()
    }

    func turn(_ side: CameraSide, to angle: CGFloat) { queue.async { [weak self] in self?.turnNow(side, to: angle) } }

    private func turnNow(_ side: CameraSide, to angle: CGFloat) {
        for link in links[side] ?? [] where link.isVideoRotationAngleSupported(angle) && link.videoRotationAngle != angle { link.videoRotationAngle = angle }
    }

    func take(_ side: CameraSide, usesFlash: Bool) async throws -> UIImage {
        let data = try await withCheckedThrowingContinuation { (done: CheckedContinuation<Data, any Error>) in
            queue.async { [self] in
                // Without a running session, Apple's camera would crash FLEX instead of failing.
                guard session.isRunning, !session.isInterrupted, let output = outputs[side],
                      let link = output.connection(with: .video), link.isActive, link.isEnabled
                else { return done.resume(throwing: CameraFailure.busy) }
                let settings = AVCapturePhotoSettings()
                if usesFlash, output.supportedFlashModes.contains(.on) { settings.flashMode = .on }
                let id = settings.uniqueID
                let catcher = PhotoCatcher { [weak self] result in
                    done.resume(with: result)
                    self?.queue.async { self?.catchers[id] = nil }
                }
                catchers[id] = catcher
                output.capturePhoto(with: settings, delegate: catcher)
            }
        }
        guard let image = UIImage(data: data) else { throw CameraFailure.noPicture }
        // A story shows two million dots, and a photo has twelve or more.
        let scale = 1920 / max(image.size.height, 1)
        guard scale < 1 else { return image }
        return await image.byPreparingThumbnail(ofSize: CGSize(width: image.size.width * scale, height: 1920)) ?? image
    }

    func stop() async {
        await withCheckedContinuation { done in
            queue.async { [self] in
                if session.isRunning { session.stopRunning() }
                done.resume()
            }
        }
    }

    private func run(_ work: @escaping @Sendable () throws -> Void) async throws {
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, any Error>) in
            queue.async { done.resume(with: Result(catching: work)) }
        }
    }
}

/// Waits for one photo, and answers exactly once.
private final class PhotoCatcher: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var onDone: ((Result<Data, any Error>) -> Void)?

    init(onDone: @escaping (Result<Data, any Error>) -> Void) { self.onDone = onDone }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?) {
        guard error == nil, let data = photo.fileDataRepresentation() else { return answer(.failure(CameraFailure.noPicture)) }
        answer(.success(data))
    }

    /// Always the last call, also when no photo came.
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor settings: AVCaptureResolvedPhotoSettings, error: (any Error)?) {
        answer(.failure(CameraFailure.noPicture))
    }

    private func answer(_ result: Result<Data, any Error>) {
        lock.lock()
        let done = onDone
        onDone = nil
        lock.unlock()
        done?(result)
    }
}
