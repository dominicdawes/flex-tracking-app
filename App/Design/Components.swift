import FlexCore
import SwiftUI

struct ScreenBackground: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: Theme.background, location: 0), .init(color: Theme.background, location: 0.6),
                .init(color: Theme.backgroundEnd, location: 1),
            ],
            startPoint: .top, endPoint: .bottom
        )
        .ignoresSafeArea()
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
    @State private var showsProfile = LaunchOptions.current.detail == .profile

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
