import FlexCore
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// The same name as in project.yml.
    static let flexPlan = UTType(exportedAs: "com.dominicdawes.flex.plan")
}

/// The share choices of a routine or program: a picture, a file for another FLEX user, or paper (S43, C3).
struct PlanShareMenu: ToolbarContent {
    /// Nil hides the picture.
    let card: (() -> ShareCard)?
    let plan: () -> PlanFile
    @Binding var shared: PlanShare?

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .secondaryAction) {
            if let card { Button("Share a picture", systemImage: "photo") { shared = .picture(card()) } }
            Button("Send to a FLEX user", systemImage: "square.and.arrow.up") { shared = .plan(plan(), .file) }
            Button("PDF", systemImage: "doc.richtext") { shared = .plan(plan(), .pdf) }
        }
    }
}

enum PlanShare: Identifiable {
    enum Kind: Sendable { case file, pdf }

    case picture(ShareCard), plan(PlanFile, Kind)

    var id: String {
        switch self {
        case .picture: "picture"
        case .plan(_, .file): "file"
        case .plan(_, .pdf): "pdf"
        }
    }
}

struct PlanShareSheet: View {
    @Environment(\.dismiss) private var dismiss
    let share: PlanShare
    @State private var file: URL?
    @State private var error: String?

    var body: some View {
        switch share {
        case .picture(let card): ShareView(card: card)
        case .plan(let plan, let kind):
            Group {
                if let file { ShareSheet(items: [file]) } else { ProgressView("Making your file").frame(maxWidth: .infinity, maxHeight: .infinity) }
            }
            .task {
                do { file = try await PlanPaper.write(plan, as: kind) } catch { self.error = error.localizedDescription }
            }
            .alert("That did not work", isPresented: Binding(get: { error != nil }, set: { _ in dismiss() })) {
                Button("OK", role: .cancel) { dismiss() }
            } message: {
                Text(error ?? "")
            }
            .onDisappear(perform: PlanPaper.clean)
            .presentationDetents([.medium, .large])
        }
    }
}

/// Makes the plan file and the PDF, away from the main thread.
enum PlanPaper {
    private static var folder: URL { FileManager.default.temporaryDirectory.appending(path: "Plan", directoryHint: .isDirectory) }

    static func clean() { try? FileManager.default.removeItem(at: folder) }

    @concurrent
    static func write(_ plan: PlanFile, as kind: PlanShare.Kind) async throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // The name comes from the user, and a file name may not hold a slash or be endless.
        let safe = plan.name.map { $0.isLetter || $0.isNumber || " -_".contains($0) ? $0 : "-" }.prefix(60)
        let name = safe.isEmpty ? "FLEX plan" : String(safe)
        let file = folder.appending(path: "\(name).\(kind == .file ? PlanFile.fileExtension : "pdf")")
        let data = kind == .file ? try plan.encoded() : pdf(plan.lines(weekdays: Calendar.current.weekdaySymbols))
        try data.write(to: file, options: [.atomic, .completeFileProtection])
        return file
    }

    /// Black on white, on the paper this region uses. A row never breaks across pages.
    static func pdf(_ lines: [PlanLine], isMetric: Bool = Locale.current.measurementSystem != .us) -> Data {
        let page = isMetric ? CGRect(x: 0, y: 0, width: 595, height: 842) : CGRect(x: 0, y: 0, width: 612, height: 792)
        let margin: CGFloat = 48, width = page.width - margin * 2
        return UIGraphicsPDFRenderer(bounds: page).pdfData { context in
            var y = page.height // so the first line starts a page
            for line in lines {
                let (font, space): (UIFont, CGFloat) = switch line.style {
                case .title: (UIFont(name: "InstrumentSerif-Regular", size: 32) ?? .systemFont(ofSize: 32), 0)
                case .heading: (UIFont(name: "InstrumentSerif-Regular", size: 20) ?? .systemFont(ofSize: 20), 18)
                case .name: (.systemFont(ofSize: 11, weight: .medium), 5)
                case .text: (.systemFont(ofSize: 10), 3)
                }
                let color: UIColor = line.style == .text ? .darkGray : .black
                let left = NSAttributedString(string: line.text, attributes: [.font: font, .foregroundColor: color])
                let right = NSAttributedString(string: line.value, attributes: [.font: UIFont.systemFont(ofSize: 11), .foregroundColor: UIColor.darkGray])
                let leftWidth = line.value.isEmpty ? width : width * 0.5, rightWidth = width * 0.5 - 12
                func height(_ text: NSAttributedString, _ width: CGFloat) -> CGFloat {
                    ceil(text.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height)
                }
                let tall = min(max(height(left, leftWidth), line.value.isEmpty ? 0 : height(right, rightWidth)), page.height - margin * 2)
                // A heading keeps room for a line under it.
                if y + space + tall + (line.style == .heading ? 30 : 0) > page.height - margin {
                    context.beginPage()
                    y = margin
                } else {
                    y += space
                }
                left.draw(with: CGRect(x: margin, y: y, width: leftWidth, height: tall), options: [.usesLineFragmentOrigin, .usesFontLeading, .truncatesLastVisibleLine], context: nil)
                if !line.value.isEmpty {
                    right.draw(with: CGRect(x: margin + width * 0.5 + 12, y: y, width: rightWidth, height: tall), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
                }
                y += tall
            }
        }
    }
}

// MARK: Adding a plan

/// A plan file that was read, to look at before it is added.
struct OpenedPlan: Identifiable, Sendable {
    let id = UUID()
    let plan: PlanFile
    /// Names this iPhone does not have yet.
    let newNames: Set<UUID>

    @concurrent
    static func read(_ file: URL, library: [Exercise]) async throws -> OpenedPlan {
        let isOpen = file.startAccessingSecurityScopedResource()
        defer { if isOpen { file.stopAccessingSecurityScopedResource() } }
        // Look at the size first, so a huge file is never loaded.
        if let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > PlanFile.largestFile { throw PlanFile.ReadError.tooLarge }
        return OpenedPlan(try PlanFile(data: Data(contentsOf: file)), library: library)
    }

    init(_ plan: PlanFile, library: [Exercise]) {
        self.plan = plan
        newNames = Set(plan.newExercises(for: library).map(\.id))
    }

    static func text(_ error: any Error) -> String {
        switch error as? PlanFile.ReadError {
        case .notAPlan: "This file is not a FLEX plan."
        case .tooLarge: "This file is too large for a FLEX plan."
        case .tooNew: "This plan comes from a newer version of FLEX. Update FLEX, then try again."
        case nil: error.localizedDescription
        }
    }
}

struct PlanFilePreview: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let opened: OpenedPlan
    /// The page of what was added.
    let onAdd: (WorkoutsView.Route?) -> Void
    @State private var error: String?

    var body: some View {
        let plan = opened.plan, names = Dictionary(plan.exercises.map { ($0.id, $0.name) }) { first, _ in first }
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(plan.name).font(.flexDisplay).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                        if let details = plan.program?.details ?? plan.routines.first?.details, !details.isEmpty { Text(details).foregroundStyle(Theme.textSecondary) }
                        Text(summary(plan)).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
                    }
                } footer: {
                    if !opened.newNames.isEmpty {
                        Text("\(opened.newNames.count) \(opened.newNames.count == 1 ? "exercise is" : "exercises are") new and will be added to your library.").foregroundStyle(Theme.textSecondary)
                    }
                }
                .listRowBackground(Theme.surface)
                ForEach(plan.workouts) { workout in
                    Section {
                        ForEach(workout.blocks.flatMap(\.exercises)) { exercise in
                            LabeledContent {
                                Text(exercise.summary).foregroundStyle(Theme.textSecondary)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(names[exercise.exerciseId] ?? "Exercise").foregroundStyle(Theme.text)
                                    if opened.newNames.contains(exercise.exerciseId) { Text("New").font(.flexFootnote).foregroundStyle(Theme.accentText) }
                                }
                            }
                        }
                    } header: {
                        Text(workout.name).foregroundStyle(Theme.textSecondary)
                    }
                    .listRowBackground(Theme.surface)
                }
            }
            .flexList()
            .navigationTitle("Add a plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Add", action: add) }
            }
        }
        .flexStyle()
        .errorAlert($error)
    }

    private func summary(_ plan: PlanFile) -> String {
        func count(_ number: Int, _ word: String) -> String { "\(number) \(word)\(number == 1 ? "" : "s")" }
        let weeks = plan.program.map { count($0.phases.flatMap(\.weeks).count, "week") }
        return [weeks, plan.routines.isEmpty ? nil : count(plan.routines.count, "routine"), count(plan.workouts.count, "workout")].compactMap(\.self).joined(separator: " · ")
    }

    private func add() {
        do {
            let added = try model.add(opened.plan)
            dismiss()
            onAdd(added)
        } catch {
            self.error = error.localizedDescription
        }
    }
}
