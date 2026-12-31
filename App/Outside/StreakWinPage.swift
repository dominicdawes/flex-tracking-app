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

/// The flame fills up, the count goes up by one, and dots fly for three seconds.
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
                    WinFlame(start: start).frame(height: 230).scaleEffect(isBig ? 1.08 : 1, anchor: .bottom)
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

/// The flame, filling from the bottom. Its clock stops once it is full.
private struct WinFlame: View {
    static let fill = 0.9
    let start: Date?
    @State private var isFull = false

    var body: some View {
        TimelineView(.animation(paused: start == nil || isFull)) { time in
            let part = start.map { min(1, max(0, time.date.timeIntervalSince($0) / Self.fill)) } ?? 0
            FlameView(lit: isFull ? 1 : 1 - pow(1 - part, 2), color: Theme.accentText)
        }
        .task(id: start) {
            guard let start else { return }
            try? await Task.sleep(for: .seconds(max(0, start.timeIntervalSinceNow) + Self.fill))
            if !Task.isCancelled { isFull = true }
        }
    }
}

/// A ring of dots, then dots that fly up and fall. Gone after three seconds.
private struct WinDots: View {
    private static let length = 3.0
    let start: Date?
    @State private var isOver = false

    private struct Dot { let angle, speed, size, delay: Double, color: Int }

    /// The same every time, so nothing is random while drawing.
    private static let dots: [Dot] = (0..<110).map { index in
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
