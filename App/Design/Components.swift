import FlexCore
import SwiftUI

struct ScreenBackground: View {
    var body: some View { ScreenGradient().ignoresSafeArea() }
}

private struct ScreenGradient: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: Theme.background, location: 0), .init(color: Theme.background, location: 0.6),
                .init(color: Theme.backgroundEnd, location: 1),
            ],
            startPoint: .top, endPoint: .bottom
        )
    }
}

extension View {
    /// The screen's background, with buttons that stay at the bottom. Content
    /// fades out above them, and the background runs on without an edge.
    /// Screens inside a tab pass `inTab`, so their buttons clear the tab bar.
    func screenBackground<Bar: View>(inTab: Bool = false, @ViewBuilder bottomBar: () -> Bar) -> some View {
        modifier(BottomBarScreen(bar: bottomBar(), inTab: inTab))
    }

    /// Lets the end of a tab's screen scroll clear of the floating tab bar.
    func tabBarRoom() -> some View {
        modifier(TabBarRoom())
    }

    /// A small sans title that fades in at the top once the large serif one has
    /// scrolled away. What scrolls under it blurs and fades out. Put this on the
    /// scroll view, `headerPage()` on what is inside it, and `largeTitle` on the
    /// large title. `start` shows in the same place until then. `isLeading` puts it
    /// on the left, for a bar whose buttons leave no room in the middle.
    func collapsingHeader(_ title: String, start: String = "", isLeading: Bool = false, below bottom: CGFloat) -> some View {
        modifier(CollapsingHeader(title: title, start: start, isLeading: isLeading, bottom: bottom))
    }

    func headerPage() -> some View { coordinateSpace(.named(CollapsingHeader.space)) }

    /// Measures where the large title ends on its page.
    func largeTitle(bottom: Binding<CGFloat>) -> some View {
        onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(CollapsingHeader.space)).maxY } action: { bottom.wrappedValue = $0 }
    }

    /// The profile button of a tab's first screen. It stays in place as the page scrolls.
    func profileButton() -> some View { modifier(ProfileButton()) }

    /// A pill that floats over the screen. Mostly solid, so what scrolls behind
    /// it never makes its text hard to read.
    func floating(cornerRadius: CGFloat = 32) -> some View {
        modifier(Floating(cornerRadius: cornerRadius))
    }
}

private struct TabBarHeight: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    /// How much of a tab's screen the floating bars cover, above the safe area.
    var tabBarHeight: CGFloat {
        get { self[TabBarHeight.self] }
        set { self[TabBarHeight.self] = newValue }
    }
}

private struct TabBarRoom: ViewModifier {
    @Environment(\.tabBarHeight) private var height

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: height).allowsHitTesting(false) }
    }
}

private struct Floating: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var isSolid
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        return content
            // No live blur, which would cost time on every scrolled frame.
            .background { shape.fill(Theme.surfaceRaised.opacity(isSolid ? 1 : 0.98)).shadow(color: .black.opacity(0.3), radius: 12, y: 4) }
            .overlay { shape.strokeBorder(Theme.border, lineWidth: 1).allowsHitTesting(false) }
    }
}

private struct BottomBarScreen<Bar: View>: ViewModifier {
    let bar: Bar
    let inTab: Bool
    @Environment(\.tabBarHeight) private var tabBarHeight
    @State private var screen = CGRect.zero

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bar.padding(.bottom, inTab ? tabBarHeight : 0).background { BarFade(screen: screen) }
            }
            .background {
                ScreenGradient().onGeometryChange(for: CGRect.self) { $0.frame(in: .named(BarFade.space)) } action: { screen = $0 }
                    .ignoresSafeArea()
            }
            .coordinateSpace(.named(BarFade.space))
    }
}

/// Draws the same part of the background again, in the same place, so it hides
/// what scrolls under the buttons but cannot be seen itself.
private struct BarFade: View {
    nonisolated static let space = "screen"
    private static let height: CGFloat = 32

    let screen: CGRect

    var body: some View {
        GeometryReader { bar in
            ScreenGradient()
                .frame(width: bar.size.width, height: screen.height)
                .offset(y: screen.minY - bar.frame(in: .named(Self.space)).minY)
        }
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: Self.height)
                Color.black
            }
        }
        .padding(.top, -Self.height)
        .ignoresSafeArea(edges: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct CollapsingHeader: ViewModifier {
    nonisolated static let space = "header page"

    let title: String
    let start: String
    let isLeading: Bool
    let bottom: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isCollapsed = false

    func body(content: Content) -> some View {
        content
            // Reports only when the answer changes, not on every scrolled frame.
            .onScrollGeometryChange(for: Bool.self) { [bottom] in
                bottom > 0 && $0.contentOffset.y + $0.contentInsets.top > bottom
            } action: { _, isPast in
                withAnimation(reducesMotion ? nil : .easeOut(duration: 0.2)) { isCollapsed = isPast }
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .overlay { fade }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    // Not just clear: VoiceOver still reads a clear title in a bar.
                    ZStack(alignment: isLeading ? .leading : .center) {
                        // Holds the place: a bar drops an item that starts out empty, and never shows it again.
                        Color.clear.frame(width: 160, height: 28).accessibilityHidden(true)
                        if isCollapsed { label(title) } else if !start.isEmpty { label(start) }
                    }
                }
            }
    }

    /// The system blurs what is under the bar. This also darkens it, or lightens
    /// it in light mode, so it never shows through the small title.
    private var fade: some View {
        GeometryReader { page in
            let bar = page.safeAreaInsets.top
            LinearGradient(
                stops: [
                    .init(color: Theme.background.opacity(0.9), location: 0), .init(color: Theme.background.opacity(0.8), location: 0.7),
                    .init(color: Theme.background.opacity(0), location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: bar)
            .offset(y: -bar)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.flexHeadline)
            .foregroundStyle(Theme.text)
            .lineLimit(1)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .accessibilityAddTraits(.isHeader)
            .transition(.opacity)
    }
}

private struct ProfileButton: ViewModifier {
    @State private var showsProfile = TabHeader.opensProfile

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showsProfile = true } label: {
                        Image(systemName: "person.fill").foregroundStyle(Theme.text)
                    }
                    .accessibilityLabel("Profile and settings")
                }
            }
            .sheet(isPresented: $showsProfile) { ProfileView() }
    }
}

/// A screen title in Instrument Serif, ending in italics.
struct DisplayTitle: View {
    let lead: String
    let accent: String
    /// Whether the two are halves of one word.
    var isOneWord = false

    var body: some View {
        Text("\(lead)\(isOneWord ? "" : " ")\(Text(accent).font(.flexDisplayItalic))")
            .font(.flexDisplay)
            .foregroundStyle(Theme.text)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The top of every tab: its title and the profile picture.
struct TabHeader: View {
    let lead: String
    let accent: String
    @State private var showsProfile = TabHeader.opensProfile

    /// For screenshots of Profile and its pages.
    static var opensProfile: Bool { LaunchOptions.current.detail.map(DetailScreen.inProfile.contains) ?? false }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            DisplayTitle(lead: lead, accent: accent)
            Spacer(minLength: 0)
            Button { showsProfile = true } label: {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Profile and settings")
        }
        .sheet(isPresented: $showsProfile) { ProfileView() }
    }
}

/// Words without a background that take a tap over 44 points of height. A frame
/// around a plain button only adds empty space, and taps there do nothing.
struct TextButtonStyle: ButtonStyle {
    var color = Theme.accentText
    var maxWidth: CGFloat?

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(color)
            .frame(maxWidth: maxWidth, minHeight: 44)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.flexHeadline)
            .multilineTextAlignment(.center)
            .foregroundStyle(isEnabled ? Theme.onAccent : Theme.textSecondary)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(isEnabled ? Theme.accent : Theme.surfaceRaised, in: .capsule)
            .overlay { Capsule().strokeBorder(Theme.border, lineWidth: isEnabled ? 0 : 1) }
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.flexHeadline)
            .multilineTextAlignment(.center)
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Theme.surfaceRaised, in: .capsule)
            // In light mode the bar at the bottom has the same grey.
            .overlay { Capsule().strokeBorder(Theme.border, lineWidth: 1) }
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

extension View {
    func card() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(
                    colors: [Theme.surface, Theme.surfaceEnd], startPoint: .topLeading, endPoint: .bottomTrailing
                ),
                in: .rect(cornerRadius: 16)
            )
    }

    /// A list or form on FLEX's background.
    func flexList() -> some View {
        scrollContentBackground(.hidden).background(ScreenBackground())
    }

    func errorAlert(_ message: Binding<String?>, title: String = "That could not be saved") -> some View {
        alert(title, isPresented: Binding(
            get: { message.wrappedValue != nil }, set: { if !$0 { message.wrappedValue = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }
}
