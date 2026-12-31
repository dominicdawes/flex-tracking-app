import AVKit
import FlexCore
import PhotosUI
import SwiftUI

/// The camera for a story, edge to edge. The controls lie on the picture (C12).
struct StoryCameraView: View {
    enum Result { case shot(CameraShot), library(PhotosPickerItem), closed }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let onDone: (Result) -> Void
    @State private var model = StoryCameraModel()
    @State private var picked: PhotosPickerItem?
    @State private var place = SmallPicturePlace()
    /// While a finger holds the small picture.
    @State private var drag: CGSize?
    /// Where the small picture is now, also during the drag. The controls are on the other side.
    @State private var isLeft = true
    /// Where the user tapped to focus. It fades after a moment.
    @State private var focus: FocusTap?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let setup = model.setup {
                pictures(setup)
                shade
                if let left = model.countdown { number(left) }
                controls(setup)
            }
            if model.blinks { Color.black.ignoresSafeArea().allowsHitTesting(false) }
        }
        .environment(\.colorScheme, .dark)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .onCameraCaptureEvent(isEnabled: model.isReady) { if $0.phase == .ended { take() } } // the volume buttons and Camera Control
        .errorAlert($model.error, title: "Camera")
        .onAppear { model.open() }
        .onDisappear { model.close() }
        .onChange(of: picked) { _, item in if let item { onDone(.library(item)) } }
        .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: model.setup)
    }

    // MARK: The pictures

    private func pictures(_ setup: CameraSetup) -> some View {
        GeometryReader { screen in
            let top = screen.safeAreaInsets.top, room = Self.room(in: screen.size, top: top), home = Self.corner(of: place, in: room)
            ZStack(alignment: .topLeading) {
                ForEach(CameraSide.allCases, id: \.self) { side in
                    if let view = model.previews[side], setup.sides.contains(side) {
                        let isSmall = setup.small == side
                        CameraPreview(view: view)
                            .id(ObjectIdentifier(view))
                            .clipShape(.rect(cornerRadius: isSmall ? 20 : 0))
                            .accessibilityHidden(true)
                            .overlay {
                                if isSmall {
                                    Button { model.turn() } label: {
                                        RoundedRectangle(cornerRadius: 20).strokeBorder(.black, lineWidth: 3).contentShape(.rect(cornerRadius: 20))
                                    }
                                    .buttonStyle(.plain)
                                    .highPriorityGesture(move(from: home, in: room))
                                    .accessibilityLabel("Swap the two pictures")
                                    .accessibilityAction(named: "Move to the other side") {
                                        withAnimation(glide) {
                                            place.changeSide()
                                            isLeft = place.isLeft
                                        }
                                    }
                                }
                            }
                            .contentShape(.rect)
                            .onTapGesture { point in
                                guard !isSmall, model.focus(side, at: point) else { return }
                                focus = FocusTap(point: point)
                            }
                            .frame(width: isSmall ? Self.small.width : screen.size.width, height: isSmall ? Self.small.height : screen.size.height + top + screen.safeAreaInsets.bottom)
                            .offset(x: isSmall ? home.x + (drag?.width ?? 0) : 0, y: isSmall ? home.y + (drag?.height ?? 0) : 0)
                            .zIndex(isSmall ? 1 : 0)
                    }
                }
                if let focus { FocusMark().id(focus.id).position(focus.point).allowsHitTesting(false).zIndex(0.5) }
            }
            .ignoresSafeArea()
        }
        .task(id: focus?.id) {
            guard focus != nil else { return }
            // Tests look only after a second or two.
            try? await Task.sleep(for: .seconds(LaunchOptions.current.usesDemoData ? 4 : 1.2))
            if !Task.isCancelled { withAnimation(.easeOut(duration: 0.3)) { focus = nil } }
        }
        .onChange(of: model.setup?.main) { focus = nil }
        .opacity(model.isReady ? 1 : 0.4)
    }

    private static let small = CGSize(width: 120, height: 160)

    /// Where the top left corner of the small picture may be: a little off the edges, and above the zoom.
    private static func room(in screen: CGSize, top: CGFloat) -> CGRect {
        CGRect(x: 12, y: top + 8, width: max(1, screen.width - 24 - small.width), height: max(1, screen.height - 8 - small.height - 210))
    }

    private static func corner(of place: SmallPicturePlace, in room: CGRect) -> CGPoint {
        CGPoint(x: place.isLeft ? room.minX : room.maxX, y: room.minY + place.height * room.height)
    }

    /// Follows the finger, then slides to the nearest side, as in FaceTime.
    private func move(from home: CGPoint, in room: CGRect) -> some Gesture {
        // Not measured on the picture itself, because that moves along with the finger.
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { touch in
                drag = touch.translation
                let nowLeft = (home.x + touch.translation.width - room.minX) / room.width < 0.5
                if nowLeft != isLeft { withAnimation(.easeInOut(duration: 0.2)) { isLeft = nowLeft } }
            }
            .onEnded { touch in
                withAnimation(glide) {
                    place.settle(
                        x: (home.x + touch.predictedEndTranslation.width - room.minX) / room.width,
                        y: (home.y + touch.predictedEndTranslation.height - room.minY) / room.height
                    )
                    drag = nil
                    isLeft = place.isLeft
                }
            }
    }

    private var glide: Animation { reduceMotion ? .easeInOut(duration: 0.15) : .spring(duration: 0.35, bounce: 0.15) }

    /// Keeps white symbols readable on a bright picture.
    private var shade: some View {
        LinearGradient(
            stops: [.init(color: .black.opacity(0.45), location: 0), .init(color: .clear, location: 0.2), .init(color: .clear, location: 0.66), .init(color: .black.opacity(0.65), location: 1)],
            startPoint: .top, endPoint: .bottom
        )
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func number(_ left: Int) -> some View {
        Text("\(left)")
            .font(.custom("InstrumentSerif-Regular", fixedSize: 200))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.5), radius: 12)
            .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
            .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: left)
            .allowsHitTesting(false)
            .accessibilityLabel("Picture in \(left)")
    }

    // MARK: The controls

    private func controls(_ setup: CameraSetup) -> some View {
        VStack(spacing: 14) {
            // The other side from the small picture. It fades out here and in there.
            column(setup)
                .id(isLeft)
                .transition(.opacity)
                .frame(maxWidth: .infinity, alignment: isLeft ? .trailing : .leading)
            Spacer(minLength: 0)
            zooms(setup.main)
            HStack {
                PhotosPicker(selection: $picked, matching: .images) { CameraIcon("photo.on.rectangle") }.accessibilityLabel("Pick a photo")
                Spacer()
                shutter
                Spacer()
                icon("arrow.triangle.2.circlepath", "Turn the camera around") { model.turn() }
                    .opacity(setup.canTurn ? 1 : 0)
                    .disabled(!setup.canTurn)
                    // The small picture already says it.
                    .accessibilityHidden(!setup.canTurn || setup.mode == .both)
            }
            .padding(.horizontal, 32)
            if setup.modes.count > 1 {
                HStack(spacing: 20) {
                    ForEach(setup.modes) { mode in
                        Button { model.choose(mode) } label: {
                            Text(mode.title)
                                .font(.flexHeadline)
                                .foregroundStyle(.white.opacity(mode == setup.mode ? 1 : 0.7))
                                .padding(.vertical, 8)
                                .overlay(alignment: .bottom) { if mode == setup.mode { Theme.accent.frame(height: 2) } }
                                .frame(minWidth: 56, minHeight: 44)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(mode == setup.mode ? .isSelected : [])
                        .accessibilityIdentifier("camera-\(mode.rawValue)") // the page below has a Back button too
                    }
                }
                .shadow(color: .black.opacity(0.6), radius: 3)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    /// Close, flash and timer.
    private func column(_ setup: CameraSetup) -> some View {
        VStack(spacing: 8) {
            icon("xmark", "Close") { onDone(.closed) }
            if !model.flashes.isDisjoint(with: setup.sides) {
                icon(setup.usesFlash ? "bolt.fill" : "bolt.slash", "Flash", value: setup.usesFlash ? "On" : "Off") { model.setup?.usesFlash.toggle() }
            }
            icon("timer", "Timer", value: setup.delay == 0 ? "Off" : "\(setup.delay) seconds") { model.setup?.nextDelay() }
                .overlay(alignment: .bottom) {
                    if setup.delay > 0 { Text("\(setup.delay)").font(.flexCaption).foregroundStyle(Theme.accent).offset(y: 6).allowsHitTesting(false).accessibilityHidden(true) }
                }
        }
    }

    /// One tap for each lens of the large picture.
    @ViewBuilder
    private func zooms(_ side: CameraSide) -> some View {
        let steps = model.zooms[side] ?? []
        HStack(spacing: 2) {
            if steps.count > 1 {
                ForEach(steps, id: \.self) { step in
                    let isOn = model.zoom(of: side) == step
                    Button { model.zoom(side, to: step) } label: {
                        Text(isOn ? "\(CameraZoom.text(step))×" : CameraZoom.text(step))
                            .font(.flexSubheadlineMedium)
                            .monospacedDigit()
                            .foregroundStyle(isOn ? Theme.accent : .white)
                            .frame(width: isOn ? 38 : 30, height: isOn ? 38 : 30)
                            .background(.black.opacity(0.45), in: .circle)
                            .frame(width: 44, height: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Zoom \(CameraZoom.text(step)) times")
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        }
        .frame(height: 44) // the same height without them, so nothing jumps
        .dynamicTypeSize(...DynamicTypeSize.large)
    }

    private var shutter: some View {
        Button { take() } label: {
            Circle().fill(.white).padding(5)
                .overlay { Circle().strokeBorder(.white, lineWidth: 3) }
                .frame(width: 68, height: 68)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .opacity(model.isReady ? 1 : 0.5)
        .accessibilityLabel(model.countdown == nil ? "Take the picture" : "Stop the timer")
    }

    private func icon(_ symbol: String, _ label: String, value: String = "", action: @escaping () -> Void) -> some View {
        Button(action: action) { CameraIcon(symbol) }.buttonStyle(.plain).accessibilityLabel(label).accessibilityValue(value)
    }

    private func take() {
        model.press { shot in
            var shot = shot
            shot.place = place
            onDone(.shot(shot))
        }
    }
}

/// A view of its own, because a photo picker makes its label outside the main actor.
private struct CameraIcon: View {
    private let symbol: String

    nonisolated init(_ symbol: String) { self.symbol = symbol }

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 22, weight: .medium))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.6), radius: 3)
            .frame(width: 48, height: 48)
            .contentShape(.rect)
    }
}

private struct FocusTap: Equatable {
    let id = UUID()
    let point: CGPoint
}

/// A thin lime square that closes in on the tap.
private struct FocusMark: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isClose = false

    var body: some View {
        RoundedRectangle(cornerRadius: 12)
            .stroke(Theme.accent, lineWidth: 2)
            .frame(width: 76, height: 76)
            .shadow(color: .black.opacity(0.5), radius: 2)
            .scaleEffect(isClose || reduceMotion ? 1 : 1.35)
            .animation(.easeOut(duration: 0.2), value: isClose)
            .onAppear { isClose = true }
            .accessibilityElement()
            .accessibilityLabel("Focused here")
    }
}

/// The camera makes its own view. SwiftUI only gives it a place.
private struct CameraPreview: UIViewRepresentable {
    let view: UIView

    func makeUIView(context: Context) -> UIView { view }
    func updateUIView(_ view: UIView, context: Context) {}
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIView, context: Context) -> CGSize? { proposal.replacingUnspecifiedDimensions() }
}

/// Starts and stops the cameras one after the other, however fast the user taps.
@MainActor @Observable
final class StoryCameraModel {
    var setup: CameraSetup?
    var error: String?
    private(set) var previews: [CameraSide: UIView] = [:]
    private(set) var flashes: Set<CameraSide> = []
    private(set) var zooms: [CameraSide: [Double]] = [:]
    private var chosenZooms: [CameraSide: Double] = [:]
    private(set) var isReady = false
    private(set) var countdown: Int?
    /// A short black screen, so that the user sees that the picture was taken.
    private(set) var blinks = false

    private let camera: any StoryCamera = StoryCameras.make()
    private var running: Set<CameraSide> = []
    private var work: Task<Void, Never>?
    private var taking: Task<Void, Never>?
    private var isClosed = false

    func open() {
        guard setup == nil else { return }
        setup = CameraSetup(sides: camera.sides, supportsBoth: camera.supportsBoth)
        guard setup != nil else { return error = CameraFailure.noCamera.localizedDescription }
        camera.onFailure = { [weak self] in
            self?.running = []
            self?.isReady = false
            self?.follow()
        }
        follow()
    }

    func close() {
        isClosed = true
        taking?.cancel()
        let before = work
        work = Task { [camera] in
            await before?.value
            await camera.stop()
        }
    }

    func choose(_ mode: CameraSetup.Mode) {
        guard taking == nil else { return }
        setup?.choose(mode)
        follow()
    }

    func turn() {
        guard taking == nil else { return }
        setup?.turn()
        follow()
    }

    func zoom(of side: CameraSide) -> Double { chosenZooms[side] ?? 1 }

    func zoom(_ side: CameraSide, to zoom: Double) {
        guard isReady else { return }
        chosenZooms[side] = zoom
        camera.zoom(side, to: zoom)
    }

    /// Whether the camera took the point.
    func focus(_ side: CameraSide, at point: CGPoint) -> Bool {
        guard isReady, taking == nil else { return false }
        camera.focus(side, at: point)
        return true
    }

    /// Makes the cameras match the setup. Swapping two pictures starts nothing.
    private func follow() {
        guard !isClosed, let wanted = setup?.sides, wanted != running else { return }
        isReady = false
        let before = work
        work = Task {
            await before?.value
            guard !isClosed, let wanted = setup?.sides else { return }
            guard wanted != running else { return isReady = true }
            do {
                let feed = try await camera.start(wanted)
                (running, previews, flashes, zooms, chosenZooms) = (wanted, feed.previews, feed.flashes, feed.zooms, [:])
                isReady = setup?.sides == wanted
                if !isReady { follow() } // the user chose again while this one started
            } catch {
                running = []
                previews = [:]
                self.error = error.localizedDescription
            }
        }
    }

    /// Takes the picture, starts the timer, or stops it.
    func press(_ onTake: @escaping (CameraShot) -> Void) {
        if countdown != nil {
            taking?.cancel()
            return
        }
        guard isReady, taking == nil, let setup else { return }
        taking = Task {
            defer { (taking, countdown, blinks) = (nil, nil, false) }
            do {
                for left in stride(from: setup.delay, to: 0, by: -1) {
                    countdown = left
                    try await Task.sleep(for: .seconds(1))
                }
                countdown = nil
                blinks = true
                let photos = try await camera.take(setup.sides, usesFlash: setup.usesFlash)
                guard !Task.isCancelled, let main = photos[setup.main] else { return }
                onTake(CameraShot(main: main, small: setup.small.flatMap { photos[$0] }))
            } catch is CancellationError {
            } catch { self.error = error.localizedDescription }
        }
    }
}
