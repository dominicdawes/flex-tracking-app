import FlexCore
import PhotosUI
import SwiftUI

/// Adds a picture or a sprint time, or changes one.
struct ProgressEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    private let old: ProgressEntry?
    private let onSave: () async -> Void
    private let opensFirst: Bool
    @State private var hasOpened = false
    @State private var kind: ProgressEntry.Kind
    @State private var date: Date
    @State private var note: String
    @State private var distance: ProgressEntry.Distance
    @State private var time: String
    @State private var photo: ProgressPhoto?
    @State private var preview: UIImage?
    @State private var picked: PhotosPickerItem?
    @State private var showsCamera = false
    @State private var isBusy = false
    @State private var error: String?

    /// `opensCamera` goes straight to the camera, where there is one.
    init(kind: ProgressEntry.Kind, entry: ProgressEntry? = nil, opensCamera: Bool = false, onSave: @escaping () async -> Void) {
        old = entry
        opensFirst = opensCamera
        self.onSave = onSave
        _kind = State(initialValue: kind)
        _date = State(initialValue: entry?.date ?? .now)
        _note = State(initialValue: entry?.note ?? "")
        _distance = State(initialValue: entry?.sprint?.distance ?? .yards40)
        _time = State(initialValue: entry?.sprint?.timeText.replacingOccurrences(of: " s", with: "") ?? "")
    }

    private var sprint: ProgressEntry.Sprint? {
        kind == .sprint ? ProgressEntry.Sprint.time(from: time).map { .init(distance: distance, time: $0) } : nil
    }

    private var isReady: Bool {
        kind == .sprint ? sprint != nil : photo != nil || old?.thumbnail != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $kind) {
                        ForEach(ProgressEntry.Kind.allCases, id: \.self) { Text($0.title) }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets())
                }
                .listRowBackground(Color.clear)
                if kind == .sprint {
                    Section {
                        MenuPicker(title: "Distance", picked: distance.title, selection: $distance) {
                            ForEach(ProgressEntry.Distance.allCases, id: \.self) { Text($0.title) }
                        }
                        FieldRow(title: "Time") {
                            TextField("4.52", text: $time)
                                .keyboardType(.numbersAndPunctuation)
                                .multilineTextAlignment(.trailing)
                                .accessibilityLabel("Sprint time")
                        }
                    } footer: {
                        Text(time.isEmpty || sprint != nil ? "Seconds, such as 4.52, or minutes such as 1:02.30." : "FLEX cannot read that time. Type it like 4.52 or 1:02.30.")
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .listRowBackground(Theme.surface)
                }
                Section {
                    if let preview {
                        Image(uiImage: preview).resizable().scaledToFit().frame(maxHeight: 280).clipShape(.rect(cornerRadius: 12))
                            .frame(maxWidth: .infinity)
                            .accessibilityLabel("Chosen picture")
                    }
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button("Take a photo", systemImage: "camera", action: openCamera)
                    }
                    PhotosPicker(selection: $picked, matching: .images) { Label("Pick a photo", systemImage: "photo.on.rectangle") }
                } footer: {
                    Text("FLEX keeps its own smaller copy, without the photo's location. The original stays where it is.").foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
                Section {
                    DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                    TextField("Note", text: $note, axis: .vertical).accessibilityLabel("Note")
                }
                .listRowBackground(Theme.surface)
            }
            .labelStyle(.wrapping)
            .foregroundStyle(Theme.text)
            .disabled(isBusy)
            .flexList()
            .navigationTitle(old == nil ? "New entry" : "Edit entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(!isReady || isBusy) }
            }
        }
        .flexStyle()
        .task { if preview == nil, let data = old?.thumbnail { preview = await ProgressPhoto.image(data) } }
        .task {
            guard opensFirst, !hasOpened, !LaunchOptions.current.usesDemoData, UIImagePickerController.isSourceTypeAvailable(.camera) else { return }
            hasOpened = true
            openCamera()
        }
        .onChange(of: picked) { _, item in if let item { load(item) } }
        .fullScreenCover(isPresented: $showsCamera) {
            CameraPicker { image in
                showsCamera = false
                if let image { use { await ProgressPhoto.make(from: image) } }
            }
            .ignoresSafeArea()
        }
        .errorAlert($error, title: "That did not work")
    }

    private func load(_ item: PhotosPickerItem) {
        use {
            guard let data = try? await item.loadTransferable(type: Data.self) else { return nil }
            return await ProgressPhoto.make(from: data)
        }
    }

    private func use(_ make: @escaping () async -> ProgressPhoto?) {
        isBusy = true
        Task {
            defer { isBusy = false }
            guard let made = await make() else { return error = "FLEX could not open that photo." }
            photo = made
            preview = await ProgressPhoto.image(made.thumbnail)
            // An old photo belongs on the day it was taken.
            if old == nil, let taken = made.takenAt, taken <= .now { date = taken }
        }
    }

    private func openCamera() {
        Task {
            if await CameraPicker.isAllowed() { showsCamera = true } else { error = CameraPicker.notAllowed }
        }
    }

    private func save() {
        let entry = ProgressEntry(
            id: old?.id ?? UUID(), date: date, kind: kind, note: note.trimmingCharacters(in: .whitespacesAndNewlines), sprint: sprint,
            thumbnail: photo?.thumbnail ?? old?.thumbnail
        )
        isBusy = true
        Task {
            defer { isBusy = false }
            do {
                try await model.save(entry, picture: photo?.picture)
                await onSave()
                dismiss()
            } catch { self.error = error.localizedDescription }
        }
    }
}
