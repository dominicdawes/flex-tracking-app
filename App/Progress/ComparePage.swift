import FlexCore
import SwiftUI

/// Two pictures on top of each other, with a line to drag between them.
struct ComparePage: View {
    @Environment(AppModel.self) private var model
    let kind: ProgressEntry.Kind
    /// Oldest first.
    @State private var entries: [ProgressEntry] = []
    @State private var before: UUID?
    @State private var after: UUID?
    @State private var first: UIImage?
    @State private var second: UIImage?
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                BeforeAfter(before: first, after: second)
                if let a = entry(before), let b = entry(after) {
                    Text(ProgressEntry.timeApart(a.date, b.date, timeZone: .current)).font(.flexHeadline).foregroundStyle(Theme.text)
                }
                VStack(spacing: 16) {
                    picker("Before", $before)
                    Divider()
                    picker("After", $after)
                }
                .card()
            }
            .padding(16)
        }
        .background(ScreenBackground())
        .navigationTitle("Compare")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            do {
                entries = try await model.progress().filter { $0.kind == kind && $0.thumbnail != nil }.reversed()
                if before == nil { (before, after) = (entries.first?.id, entries.last?.id) }
            } catch { self.error = error.localizedDescription }
        }
        .task(id: before) { first = await picture(before) }
        .task(id: after) { second = await picture(after) }
        .errorAlert($error, title: "That could not be opened")
    }

    private func entry(_ id: UUID?) -> ProgressEntry? { entries.first { $0.id == id } }

    private func picker(_ title: String, _ selection: Binding<UUID?>) -> some View {
        MenuPicker(title: title, picked: entry(selection.wrappedValue).map(name) ?? "", selection: selection) {
            ForEach(entries) { Text(name($0)).tag(UUID?.some($0.id)) }
        }
        .frame(minHeight: 44)
    }

    private func name(_ entry: ProgressEntry) -> String { entry.date.formatted(date: .abbreviated, time: .omitted) }

    private func picture(_ id: UUID?) async -> UIImage? {
        guard let id else { return nil }
        do { return try await model.progressPicture(id) } catch {
            self.error = error.localizedDescription
            return nil
        }
    }
}

private struct BeforeAfter: View {
    let before: UIImage?
    let after: UIImage?
    /// How much of the width shows the older picture.
    @State private var share = 0.5

    var body: some View {
        Theme.surfaceRaised
            .aspectRatio(3 / 4, contentMode: .fit)
            .overlay {
                GeometryReader { space in
                    let line = space.size.width * share
                    ZStack(alignment: .topLeading) {
                        picture(after, space.size)
                        picture(before, space.size).mask(alignment: .leading) { Rectangle().frame(width: line) }
                        Rectangle().fill(.white).frame(width: 2).offset(x: line - 1)
                        Image(systemName: "arrow.left.and.right")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.black)
                            .frame(width: 44, height: 44)
                            .background(.white, in: .circle)
                            .offset(x: line - 22, y: space.size.height / 2 - 22)
                    }
                    .contentShape(.rect)
                    .gesture(DragGesture().onChanged { drag in
                        guard space.size.width > 0 else { return } // no size yet, and 0 / 0 is not a number
                        share = min(max(drag.location.x / space.size.width, 0), 1)
                    })
                }
            }
            .overlay(alignment: .topLeading) { tag("Before").opacity(share > 0.25 ? 1 : 0) }
            .overlay(alignment: .topTrailing) { tag("After").opacity(share < 0.75 ? 1 : 0) }
            .clipShape(.rect(cornerRadius: 24))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Before and after")
            .accessibilityValue("\(Int((share * 100).rounded())) percent before")
            .accessibilityAdjustableAction { share = min(max(share + ($0 == .increment ? 0.1 : -0.1), 0), 1) }
    }

    private func picture(_ image: UIImage?, _ size: CGSize) -> some View {
        Color.clear
            .overlay { if let image { Image(uiImage: image).resizable().scaledToFill() } }
            .frame(width: size.width, height: size.height)
            .clipped()
    }

    private func tag(_ text: String) -> some View {
        Text(text).font(.flexFootnote).foregroundStyle(.white).padding(.horizontal, 12).padding(.vertical, 6)
            .background(.black.opacity(0.6), in: .capsule).padding(12)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}
