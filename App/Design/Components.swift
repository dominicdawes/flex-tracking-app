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
    /// scrolled away. What scrolls under it blurs and fades out. The profile
    /// button stays in place. Put it on the scroll view of a tab's first screen.
    func collapsingHeader(_ title: String, after height: CGFloat) -> some View {
        modifier(CollapsingHeader(title: title, height: height))
    }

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
    let title: String
    let height: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var isCollapsed = false
    @State private var showsProfile = TabHeader.opensProfile

    func body(content: Content) -> some View {
        content
            // Reports only when the answer changes, not on every scrolled frame.
            .onScrollGeometryChange(for: Bool.self) { [height] in
                height > 0 && $0.contentOffset.y + $0.contentInsets.top > height
            } action: { _, isPast in
                withAnimation(reducesMotion ? nil : .easeOut(duration: 0.2)) { isCollapsed = isPast }
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.flexHeadline)
                        .foregroundStyle(Theme.text)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .opacity(isCollapsed ? 1 : 0)
                        .accessibilityHidden(!isCollapsed)
                        .accessibilityAddTraits(.isHeader)
                }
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

    var body: some View {
        Text("\(lead) \(Text(accent).font(.flexDisplayItalic))")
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
    static var opensProfile: Bool { [.profile, .myGyms, .gymPage].contains(LaunchOptions.current.detail) }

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

    func errorAlert(_ message: Binding<String?>) -> some View {
        alert("That could not be saved", isPresented: Binding(
            get: { message.wrappedValue != nil }, set: { if !$0 { message.wrappedValue = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }
}
