import FlexCore
import SwiftUI

/// The session that finished the week, and with it one more week of the streak (S62).
struct StreakWin: Identifiable {
    /// Settings, on until the user turns it off.
    static let setting = "celebratesStreaks"
    static var isOn: Bool { UserDefaults.standard.object(forKey: setting) == nil || UserDefaults.standard.bool(forKey: setting) }

    let id = UUID()
    let streak: Streak
    let today: LocalDay
}

/// The flame fills up and flickers, the count goes up by one, and fireworks go off for a few seconds.
struct StreakWinPage: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var isCalm
    @AppStorage(StreakWin.setting) private var isOn = true
    @AppStorage("hasSeenStreakWin") private var hasSeen = false
    @AppStorage(AlertSetting.haptics) private var haptics = true
    @State private var offersOff = false
    @State private var start: Date?
    @State private var isLit = false
    @State private var isBig = false
    let win: StreakWin

    private var streak: Streak { win.streak }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 4) {
                    WinFlame(start: start, flickers: !isCalm).frame(height: 230).scaleEffect(isBig ? 1.08 : 1, anchor: .bottom)
                        .background { if !isCalm { WinDots(start: start).frame(width: 420, height: 900) } }
                        .padding(.top, 40)
                    Text("\(isLit ? streak.weeks : streak.weeks - 1)")
                        .font(.custom("InstrumentSerif-Regular", fixedSize: 104))
                        .foregroundStyle(Theme.text)
                        .contentTransition(.numericText(value: Double(isLit ? 1 : 0)))
                    Text("week streak").font(.flexTitle).foregroundStyle(Theme.accentText).padding(.top, -14)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(streak.weeks) week streak")
                .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 16) {
                    Text(streak.weeks == 1 ? "You started a streak" : "You kept it going").font(.flexTitle).foregroundStyle(Theme.text)
                    StreakWeek(streak: streak, today: win.today)
                    Text("\(streak.days.count) of \(streak.planned) sessions this week.").foregroundStyle(Theme.text)
                    if streak.earnsAFreeze {
                        Label("This week earns you a freeze.", systemImage: "snowflake").foregroundStyle(Theme.infoText)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
            }
            .padding(16)
        }
        .scrollClipDisabled()
        .screenBackground {
            VStack(spacing: 4) {
                Button("Continue") { dismiss() }.buttonStyle(PrimaryButtonStyle())
                if offersOff {
                    Button("Don’t show these") {
                        isOn = false
                        dismiss()
                    }
                    .buttonStyle(TextButtonStyle())
                    .accessibilityHint("You can turn them on again in Settings")
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .flexStyle()
        .sensoryFeedback(.success, trigger: isLit) { _, _ in haptics }
        .task { await play() }
    }

    private func play() async {
        guard !isLit else { return }
        offersOff = !hasSeen
        hasSeen = true
        guard !isCalm else {
            start = .distantPast
            isLit = true
            return
        }
        start = .now + 0.3 // once the page has slid in
        try? await Task.sleep(for: .seconds(0.3 + WinFlame.fill))
        withAnimation(.snappy) { isLit = true }
        withAnimation(.spring(duration: 0.25)) { isBig = true }
        try? await Task.sleep(for: .seconds(0.25))
        withAnimation(.spring(duration: 0.5, bounce: 0.5)) { isBig = false }
    }
}

/// The flame, filling from the bottom. Then it flickers for as long as the page is open.
private struct WinFlame: View {
    static let fill = 0.9
    let start: Date?
    let flickers: Bool
    @State private var isFull = false

    var body: some View {
        TimelineView(.animation(minimumInterval: isFull ? 1 / 24 : nil, paused: start == nil || isFull && !flickers)) { time in
            let age = start.map { time.date.timeIntervalSince($0) } ?? 0
            FlameView(lit: isFull ? 1 : 1 - pow(1 - min(1, max(0, age / Self.fill)), 2), color: Theme.accentText, time: flickers ? age : nil)
        }
        .task(id: start) {
            guard let start else { return }
            try? await Task.sleep(for: .seconds(max(0, start.timeIntervalSinceNow) + Self.fill))
            if !Task.isCancelled { isFull = true }
        }
    }
}

/// A ring of dots, dots that fly up and fall, then four fireworks. Gone after a few seconds.
private struct WinDots: View {
    private static let length = 3.6
    let start: Date?
    @State private var isOver = false

    private struct Dot { let angle, speed, size, delay: Double, color: Int }

    /// Where each firework goes off, from the middle of the flame, and when.
    private struct Burst { let x, y, delay, size: Double, color: Int }

    private static let bursts = [
        Burst(x: -118, y: -62, delay: 0.45, size: 88, color: 0), Burst(x: 122, y: -84, delay: 0.95, size: 100, color: 1),
        Burst(x: -108, y: 128, delay: 1.45, size: 78, color: 2), Burst(x: 112, y: 104, delay: 1.9, size: 92, color: 0),
    ]

    /// The same every time, so nothing is random while drawing.
    private static let dots: [Dot] = (0..<70).map { index in
        func part(_ step: Double) -> Double { (Double(index) * step).truncatingRemainder(dividingBy: 1) }
        return Dot(angle: -.pi / 2 + (part(0.618) - 0.5) * 2.6, speed: 160 + 620 * part(0.7549), size: 2.5 + 4 * part(0.5698), delay: 0.25 * part(0.4142), color: index % 5)
    }

    var body: some View {
        TimelineView(.animation(paused: start == nil || isOver)) { time in
            let now = start.map { time.date.timeIntervalSince($0) - WinFlame.fill } ?? -1
            Canvas { context, size in
                guard now > 0, now < Self.length, !isOver else { return }
                let colors = [Theme.accent, Theme.infoText, Theme.warningText, Theme.text, Theme.accentText]
                let middle = CGPoint(x: size.width / 2, y: size.height / 2)
                if now < 0.8 {
                    let radius = 90 + 150 * (1 - pow(1 - now / 0.8, 3))
                    var ring = Path()
                    for step in 0..<32 {
                        let angle = Double(step) / 32 * 2 * .pi
                        ring.addEllipse(in: CGRect(x: middle.x + cos(angle) * radius - 3, y: middle.y + sin(angle) * radius - 3, width: 6, height: 6))
                    }
                    context.opacity = 1 - now / 0.8
                    context.fill(ring, with: .color(Theme.accent))
                }
                for burst in Self.bursts {
                    let age = (now - burst.delay) / 1.4
                    guard age > 0, age < 1 else { continue }
                    var sparks = Path()
                    for ray in 0..<14 {
                        let angle = (Double(ray) + burst.delay) / 14 * 2 * .pi
                        for tail in 0..<4 { // each spark pulls three smaller ones behind it
                            let reach = burst.size * (1 - pow(1 - max(0, age - Double(tail) * 0.07), 3)), radius = 3.2 - Double(tail) * 0.65
                            sparks.addEllipse(in: CGRect(
                                x: middle.x + burst.x + cos(angle) * reach - radius, y: middle.y + burst.y + sin(angle) * reach + 26 * age * age - radius,
                                width: radius * 2, height: radius * 2
                            ))
                        }
                    }
                    context.opacity = min(1, (1 - age) * 2)
                    context.fill(sparks, with: .color(colors[burst.color]))
                }
                for dot in Self.dots {
                    let age = now - dot.delay
                    guard age > 0 else { continue }
                    let drag = (1 - exp(-1.6 * age)) / 1.6
                    let x = middle.x + cos(dot.angle) * dot.speed * drag, y = middle.y + sin(dot.angle) * dot.speed * drag + 95 * age * age
                    context.opacity = min(1, max(0, (Self.length - now) / 0.9))
                    context.fill(Path(ellipseIn: CGRect(x: x - dot.size, y: y - dot.size, width: dot.size * 2, height: dot.size * 2)), with: .color(colors[dot.color]))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: start) {
            guard let start else { return }
            try? await Task.sleep(for: .seconds(max(0, start.timeIntervalSinceNow) + WinFlame.fill + Self.length))
            if !Task.isCancelled { isOver = true }
        }
    }
}
