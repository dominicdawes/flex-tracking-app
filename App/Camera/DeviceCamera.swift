@preconcurrency import AVFoundation
import FlexCore
import UIKit

/// The cameras of this iPhone. Everything stays on the iPhone, and there is no sound or video.
final class DeviceCamera: StoryCamera {
    let sides: Set<CameraSide>
    let supportsBoth: Bool
    var onFailure: (() -> Void)?
    private var rig: CameraRig?
    private var views: [CameraSide: PreviewView] = [:]
    private var angles: [NSKeyValueObservation] = []
    private var failures: Task<Void, Never>?
    private var moves: [Task<Void, Never>] = []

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
            view.screen.setSessionWithNoConnection(rig.session)
            view.screen.videoGravity = .resizeAspectFill
        }
        self.rig = rig
        do {
            try await rig.prepare()
            for (side, view) in views { try rig.show(side, on: view.screen) }
            try await rig.run()
        } catch {
            await stop()
            throw error
        }
        self.views = views
        for (side, view) in views { followAngle(of: side, in: view, of: rig) }
        // Once the picture has changed a lot, the point the user tapped means nothing any more.
        moves = rig.devices.map { side, device in
            Task { [weak rig] in
                for await _ in NotificationCenter.default.notifications(named: AVCaptureDevice.subjectAreaDidChangeNotification, object: device).map({ _ in }) {
                    rig?.focus(side, at: nil)
                }
            }
        }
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
        moves.forEach { $0.cancel() }
        moves = []
        views = [:]
        let old = rig
        rig = nil
        await old?.stop()
    }

    func zoom(_ side: CameraSide, to zoom: Double) { rig?.zoom(side, to: zoom) }

    func focus(_ side: CameraSide, at point: CGPoint) {
        guard let screen = views[side]?.screen, screen.bounds.contains(point) else { return }
        let place = screen.captureDevicePointConverted(fromLayerPoint: point)
        guard place.x.isFinite, place.y.isFinite else { return }
        rig?.focus(side, at: CGPoint(x: min(max(place.x, 0), 1), y: min(max(place.y, 0), 1)))
    }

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
        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: view.screen)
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

/// Shows one camera. It must not override `layoutSubviews` or `layer`: Apple's camera can ask for
/// those on a thread of its own, and Swift then stops FLEX. That was the crash of build 2.
private final class PreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var screen: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer } // set right above
    var coordinator: AVCaptureDevice.RotationCoordinator?
    var onWindow: (() -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // A moment later, when Apple's answer knows about the window. Later answers are followed too.
        if window != nil { Task { [weak self] in if self?.window != nil { self?.onWindow?() } } }
    }
}

/// One session with one or two cameras. Starting takes a moment, so all of it happens
/// on a queue of its own, which also keeps two threads away from the same session.
/// Only what is on the screen stays on the main thread: changing it lays out the page.
private final class CameraRig: @unchecked Sendable {
    let session: AVCaptureSession
    let devices: [CameraSide: AVCaptureDevice]
    private let sides: Set<CameraSide>
    private let queue = DispatchQueue(label: "FLEX camera")
    private var outputs: [CameraSide: AVCapturePhotoOutput] = [:]
    /// Only for the camera's queue.
    private var pictures: [CameraSide: AVCaptureConnection] = [:]
    private var ports: [CameraSide: AVCaptureInput.Port] = [:]
    /// Only for the main thread.
    @MainActor private var previews: [CameraSide: AVCaptureConnection] = [:]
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

    /// First the cameras, then `show` for each screen, then `run`.
    func prepare() async throws {
        try await onQueue { [self] in
            session.beginConfiguration()
            do {
                if sides.count == 1, session.canSetSessionPreset(.photo) { session.sessionPreset = .photo }
                for side in sides { try add(side) }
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
        }
    }

    /// Between `prepare` and `run`, while the queue has nothing to do.
    @MainActor
    func show(_ side: CameraSide, on layer: AVCaptureVideoPreviewLayer) throws {
        guard let port = ports[side] else { throw CameraFailure.noCamera }
        let link = AVCaptureConnection(inputPort: port, videoPreviewLayer: layer)
        guard session.canAddConnection(link) else { throw CameraFailure.noCamera }
        session.addConnection(link)
        Self.mirror(link, side)
        Self.turn(link, to: 90)
        previews[side] = link
    }

    func run() async throws {
        try await onQueue { [self] in
            // A device with a wider lens would start at 0.5.
            for side in sides {
                zoomNow(side, to: 1, isSmooth: false)
                focusNow(side, at: nil) // the last tap is still set in the camera
            }
            session.startRunning()
            guard session.isRunning else { throw CameraFailure.busy }
        }
    }

    private func add(_ side: CameraSide) throws {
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
        guard session.canAddConnection(picture) else { throw CameraFailure.noCamera }
        session.addConnection(picture)
        Self.mirror(picture, side)
        Self.turn(picture, to: 90) // upright for most cameras, until Apple's answer comes
        outputs[side] = output
        pictures[side] = picture
        ports[side] = port
    }

    /// A selfie looks as it did on the screen, like a mirror.
    private static func mirror(_ link: AVCaptureConnection, _ side: CameraSide) {
        guard link.isVideoMirroringSupported else { return }
        link.automaticallyAdjustsVideoMirroring = false
        link.isVideoMirrored = side == .front
    }

    private static func turn(_ link: AVCaptureConnection, to angle: CGFloat) {
        if link.isVideoRotationAngleSupported(angle), link.videoRotationAngle != angle { link.videoRotationAngle = angle }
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

    /// Nil goes back to following the picture.
    func focus(_ side: CameraSide, at point: CGPoint?) { queue.async { [weak self] in self?.focusNow(side, at: point) } }

    /// Each setting is asked for first. A camera that lacks one, such as a front camera with fixed focus, would crash FLEX.
    private func focusNow(_ side: CameraSide, at point: CGPoint?) {
        guard let device = devices[side], (try? device.lockForConfiguration()) != nil else { return }
        let place = point ?? CGPoint(x: 0.5, y: 0.5)
        let focus: AVCaptureDevice.FocusMode = point == nil ? .continuousAutoFocus : .autoFocus
        if device.isFocusPointOfInterestSupported { device.focusPointOfInterest = place }
        if device.isFocusModeSupported(focus) { device.focusMode = focus }
        let light: AVCaptureDevice.ExposureMode = point == nil ? .continuousAutoExposure : .autoExpose
        if device.isExposurePointOfInterestSupported { device.exposurePointOfInterest = place }
        if device.isExposureModeSupported(light) { device.exposureMode = light }
        device.isSubjectAreaChangeMonitoringEnabled = point != nil
        device.unlockForConfiguration()
    }

    @MainActor
    func turn(_ side: CameraSide, to angle: CGFloat) {
        if let link = previews[side] { Self.turn(link, to: angle) }
        queue.async { [weak self] in if let link = self?.pictures[side] { Self.turn(link, to: angle) } }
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

    private func onQueue(_ work: @escaping @Sendable () throws -> Void) async throws {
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
