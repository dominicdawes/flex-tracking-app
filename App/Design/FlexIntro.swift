import FlexCore
import SwiftUI
import UIKit

/// FLEX opens: the name slides out from under the logo, then both fade into the app.
/// It starts where iOS's launch screen ends, and moves only once that is gone. A tap ends it, and it never waits for more than the data.
struct FlexIntro: View {
    /// The data is there, and nothing more urgent than this.
    let isReady: Bool
    /// A workout is running, so the user wants to get back to it.
    let isUrgent: Bool
    let onEnd: () -> Void
    @State private var hasPlayed = false
    /// It fades itself, because an animation started by the app drops out on its way through the scene.
    @State private var isLeaving = false
    @Environment(\.accessibilityReduceMotion) private var isCalm
    @Environment(\.scenePhase) private var scene

    var body: some View {
        IntroMark(isCalm: isCalm, isInFront: scene == .active)
            .ignoresSafeArea()
            .contentShape(.rect)
            .onTapGesture { hasPlayed = true }
            .accessibilityElement()
            .accessibilityLabel("FLEX")
            .accessibilityIdentifier("intro")
            .task(id: scene) {
                guard scene == .active, !LaunchOptions.current.holdsIntro else { return }
                guard (try? await Task.sleep(for: .seconds(IntroMarkView.length))) != nil else { return }
                hasPlayed = true
            }
            .onChange(of: isReady && (hasPlayed || isUrgent), initial: true) { _, isOver in
                if isOver { withAnimation(.easeInOut(duration: 0.25)) { isLeaving = true } completion: { onEnd() } }
            }
            .opacity(isLeaving ? 0 : 1)
            .allowsHitTesting(!isLeaving) // the page below takes taps at once
    }
}

private struct IntroMark: UIViewRepresentable {
    let isCalm: Bool
    let isInFront: Bool

    func makeUIView(context: Context) -> IntroMarkView { IntroMarkView(isCalm: isCalm) }
    func updateUIView(_ view: IntroMarkView, context: Context) { if isInFront { view.start() } }
}

/// Core Animation runs this outside FLEX, so it stays smooth while FLEX loads the data and builds its first page.
final class IntroMarkView: UIView {
    /// Until it may fade: the pause, the slide, and a moment to read the name.
    static let length = pause + slide + 0.2
    /// From the moment FLEX is in front. iOS then fades out its launch screen for 0.3 seconds, and a logo that moves under it shows twice.
    private static let pause = 0.45, slide = 0.5, gap: CGFloat = 12

    private let isCalm: Bool
    private let logo = UIImageView(image: UIImage(named: "launch-logo"))
    private let name = UILabel()
    /// Shows the name only to the right of the logo, and lets it fade in there.
    private let track = UIView()
    private let edge = CAGradientLayer()
    private var mayPlay = false, hasPlayed = false

    init(isCalm: Bool) {
        self.isCalm = isCalm
        super.init(frame: .zero)
        backgroundColor = UIColor(named: "launch-background")
        name.text = "FLEX"
        name.font = UIFont(name: "InstrumentSerif-Italic", size: 84)
        name.textColor = UIColor(red: 245 / 255, green: 245 / 255, blue: 247 / 255, alpha: 1) // as the logo
        edge.colors = [UIColor.clear.cgColor, UIColor.black.cgColor]
        (edge.startPoint, edge.endPoint) = (CGPoint(x: 0, y: 0.5), CGPoint(x: 1, y: 0.5))
        track.layer.mask = edge
        track.addSubview(name)
        addSubview(track)
        addSubview(logo)
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        name.sizeToFit()
        // A slanted X leans out of its box.
        let size = CGSize(width: name.bounds.width + 8, height: name.bounds.height), side = logo.bounds.width, whole = side + Self.gap + size.width
        logo.center = CGPoint(x: bounds.midX - (whole - side) / 2, y: bounds.midY)
        track.frame = CGRect(x: logo.frame.maxX, y: bounds.midY - size.height / 2, width: Self.gap + size.width, height: size.height)
        name.frame.origin = CGPoint(x: Self.gap, y: 0)
        edge.frame = track.bounds
        edge.locations = [0, NSNumber(value: Self.gap / track.bounds.width)]
        if !hasPlayed {
            // As on the launch screen: only the logo, in the middle.
            logo.transform = CGAffineTransform(translationX: track.bounds.width / 2, y: 0)
            track.isHidden = true
        }
        playIfReady()
    }

    func start() {
        mayPlay = true
        playIfReady()
    }

    private func playIfReady() {
        guard mayPlay, !hasPlayed, window != nil, track.bounds.width > 0 else { return }
        hasPlayed = true
        logo.transform = .identity
        track.isHidden = false
        play()
    }

    private func play() {
        let way = track.bounds.width
        if isCalm {
            // Nothing moves: the logo in the middle gives way to the logo with its name.
            let middle = CALayer()
            middle.contents = logo.image?.cgImage
            middle.frame = CGRect(x: bounds.midX - logo.bounds.width / 2, y: bounds.midY - logo.bounds.height / 2, width: logo.bounds.width, height: logo.bounds.height)
            middle.opacity = 0
            layer.addSublayer(middle)
            animate(middle, "opacity", from: 1)
            for view in [logo, track] { animate(view.layer, "opacity", from: 0) }
        } else {
            for view in [logo, track] { animate(view.layer, "transform.translation.x", from: way / 2) }
            animate(name.layer, "transform.translation.x", from: -way)
            // A wider fade while letters pass the logo.
            animate(edge, "locations", from: [0, NSNumber(value: min(1, 44 / way))])
        }
    }

    /// From there to where the layer already is.
    private func animate(_ layer: CALayer, _ path: String, from start: Any) {
        let animation = CABasicAnimation(keyPath: path)
        animation.fromValue = start
        animation.duration = Self.slide
        animation.beginTime = CACurrentMediaTime() + Self.pause
        animation.fillMode = .backwards
        animation.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        animation.timingFunction = CAMediaTimingFunction(controlPoints: 0.45, 0, 0.25, 1)
        layer.add(animation, forKey: path)
    }
}
