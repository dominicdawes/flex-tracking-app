import FlexCore
import SwiftUI

/// One set: its number, what was lifted, and a circle to finish it.
struct SetRow: View {
    let item: LiveSet
    let isOpen: Bool
    let scale: EffortScale
    let onOpen: () -> Void
    let onDone: () -> Void
    let onType: (SetType) -> Void
    let onSides: () -> Void
    let onCopy: () -> Void
    let onNote: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            menu
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 2) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) { numbers }
                        VStack(alignment: .leading, spacing: 2) { numbers }
                    }
                    if let detail = item.detail {
                        Fold(isOpen: !isOpen) { Text(detail).font(.flexFootnote).foregroundStyle(Theme.textSecondary) }
                    }
                    if let change = item.change {
                        Text(change.text)
                            .font(.flexFootnote)
                            .foregroundStyle(change.isUp ? Theme.accentText : Theme.textSecondary)
                    }
                    if !item.medals.isEmpty {
                        Label(item.medals.map(\.title).joined(separator: " · "), systemImage: "medal.fill")
                            .labelStyle(.wrapping)
                            .font(.flexFootnote)
                            .foregroundStyle(Theme.accentText)
                    }
                    if !item.entry.note.isEmpty {
                        Text(item.entry.note).font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(summary)
            .accessibilityAddTraits(isOpen ? .isSelected : [])
            .accessibilityHint("Opens the set to change it")
            Button(action: onDone) {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 30))
                    .symbolRenderingMode(item.isDone ? .palette : .monochrome)
                    .foregroundStyle(item.isDone ? Theme.onAccent : Theme.textSecondary, Theme.accent)
                    .frame(width: 48, height: 48)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.isDone ? "\(item.name) is done" : "Mark \(item.name.lowercased()) done")
            .accessibilityHint(item.isDone ? "Marks it not done" : "")
            .accessibilityAddTraits(item.isDone ? .isSelected : [])
        }
    }

    @ViewBuilder
    private var numbers: some View {
        if let weight = item.weight { Text(weight).monospacedDigit().foregroundStyle(color) }
        Text(item.amount).monospacedDigit().foregroundStyle(color)
        if scale != .hidden, let rpe = item.entry.rpe {
            Text(scale.text(rpe)).font(.flexSubheadline).foregroundStyle(item.isDone ? Theme.textSecondary : Effort.color(rpe))
        }
    }

    private var color: Color { item.isDone ? Theme.textSecondary : Theme.text }

    private var summary: String {
        [item.name, item.weight, item.amount, scale == .hidden ? nil : item.entry.rpe.map(scale.text), isOpen ? nil : item.detail, item.change?.text, item.medals.isEmpty ? nil : "Record: " + item.medals.map(\.title).joined(separator: ", ")]
            .compactMap(\.self).joined(separator: ", ")
    }

    private var menu: some View {
        Menu {
            Picker("Type", selection: Binding(get: { item.entry.type }, set: { onType($0) })) {
                ForEach(SetType.allCases, id: \.self) { Text($0.title) }
            }
            if item.measure == .reps {
                Button(item.entry.rightReps == nil ? "Count each side" : "Count both sides together", systemImage: "arrow.left.and.right", action: onSides)
            }
            Button("Copy set", systemImage: "plus.square.on.square", action: onCopy)
            Button("Note", systemImage: "note.text", action: onNote)
            Button("Delete set", systemImage: "trash", role: .destructive, action: onDelete)
        } label: {
            Text(item.badge)
                .font(.flexHeadline)
                .monospacedDigit()
                .foregroundStyle(Theme.text)
                .frame(width: 44, height: 44)
                .background(Theme.surfaceRaised, in: .circle)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityLabel("\(item.name) options")
    }
}

/// The open set, with a large weight, reps and effort.
struct SetEditor: View {
    let live: LiveModel
    let exercise: SessionExercise
    let item: LiveSet
    let scale: EffortScale
    let bands: [Equipment]
    @State private var picksBands = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if item.setup.canUsePlates {
                Picker("Enter as", selection: Binding(
                    get: { item.setup.usesPlates }, set: { live.usePlates($0, for: exercise, set: item.id) }
                )) {
                    Text("Weight").tag(false)
                    Text("Plates").tag(true)
                }
                .pickerStyle(.segmented)
            }
            if item.setup.usesPlates {
                PlateEditor(live: live, exercise: exercise, item: item)
            } else if item.setup.kind != .bodyweight || item.entry.load != nil {
                weight
            } else {
                Button("Add load", systemImage: "plus") { live.setWeight(0, of: item.id) }
                    .buttonStyle(TextButtonStyle())
            }
            amount
            if !bands.isEmpty || item.setup.kind == .band || item.setup.kind == .bodyweight { bandChips }
            if scale != .hidden {
                EffortPicker(scale: scale, name: item.name, rpe: item.entry.rpe) { rpe in live.edit(item.id) { $0.rpe = rpe } }
            }
        }
        .padding(.vertical, 8)
        .sheet(isPresented: $picksBands) {
            BandPicker(load: item.entry.load, kind: item.setup.kind) { picked, isHelping in setBands(picked, isHelping) }
        }
    }

    private var weight: some View {
        VStack(spacing: 2) {
            WeightDial(name: "\(item.name) weight", weight: (item.entry.load?.selected ?? Weight(hundredths: 0, unit: item.setup.unit)).converted(to: item.setup.unit), setup: item.setup, caption: caption) {
                live.setWeight($0, of: item.id)
            }
            if item.setup.kind == .dumbbell {
                Picker("Dumbbells", selection: Binding(
                    get: { item.setup.hands }, set: { hands in live.editSetup(exercise) { $0.hands = hands } }
                )) {
                    Text("Two dumbbells").tag(2)
                    Text("One dumbbell").tag(1)
                }
                .pickerStyle(.menu)
                .labelsHidden()
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// "lb", "lb each · 100 lb together" or "lb · 220 lb with the machine"
    private var caption: String {
        let unit = item.setup.unit.rawValue
        let first = switch item.setup.kind {
        case .dumbbell: item.setup.hands > 1 ? "\(unit) each" : unit
        case .bodyweight: "\(unit) added"
        default: unit
        }
        return [first, item.detail].compactMap(\.self).joined(separator: " · ")
    }

    @ViewBuilder
    private var amount: some View {
        switch item.measure {
        case .reps:
            if let right = item.entry.rightReps {
                reps("left reps", item.entry.reps ?? 0) { value in live.edit(item.id) { $0.reps = value } }
                reps("right reps", right) { value in live.edit(item.id) { $0.rightReps = value } }
            } else {
                reps("reps", item.entry.reps ?? 0) { value in live.edit(item.id) { $0.reps = value } }
            }
        case .time:
            number("seconds", item.entry.seconds ?? 0, step: 5) { value in live.edit(item.id) { $0.seconds = value } }
        case .distance:
            number("meters", Int(item.entry.meters ?? 0), step: 10) { value in live.edit(item.id) { $0.meters = Double(value) } }
        case .calories:
            number("calories", item.entry.calories ?? 0, step: 1) { value in live.edit(item.id) { $0.calories = value } }
        }
    }

    private func reps(_ word: String, _ value: Int, _ onChange: @escaping (Int) -> Void) -> some View {
        number(word, value, step: 1, onChange)
    }

    private func number(_ word: String, _ value: Int, step: Int, _ onChange: @escaping (Int) -> Void) -> some View {
        VStack(spacing: 2) {
            NumberField(name: "\(item.name) \(word)", value: "\(value)", unit: word, font: .flexReps) { change in
                onChange(max(0, value + change * step))
            } onType: { text in
                if let typed = Int(text), typed <= 100_000 { onChange(typed) }
            }
            Text(word).font(.flexFootnote).foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Bands (S50)

    private var worn: Set<String> { BandPicker.names(in: item.entry.load) }
    private var isHelping: Bool { BandPicker.isHelping(item.entry.load, kind: item.setup.kind) }

    private var bandChips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(bands) { band in
                    let isPicked = worn.contains(band.name)
                    Button { toggle(band) } label: {
                        HStack(spacing: 8) {
                            Circle().fill(BandPicker.color(band.name)).frame(width: 14, height: 14)
                                .overlay { Circle().strokeBorder(Theme.border, lineWidth: 1) }
                            Text(band.name).font(.flexSubheadlineMedium).foregroundStyle(Theme.text)
                        }
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(isPicked ? Theme.surfaceSelected : Theme.surfaceRaised, in: .capsule)
                        .overlay { Capsule().strokeBorder(Theme.accentText, lineWidth: isPicked ? 2 : 0) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(band.name) band")
                    .accessibilityAddTraits(isPicked ? .isSelected : [])
                }
                Button("Bands", systemImage: "slider.horizontal.3") { picksBands = true }
                    .buttonStyle(.plain)
                    .font(.flexSubheadlineMedium)
                    .foregroundStyle(Theme.accentText)
                    .frame(minHeight: 44)
            }
        }
        .scrollIndicators(.hidden)
    }

    private func toggle(_ band: Equipment) {
        var names = worn
        if names.remove(band.name) == nil { names.insert(band.name) }
        setBands(bands.filter { names.contains($0.name) }, isHelping)
    }

    private func setBands(_ picked: [Equipment], _ isHelping: Bool) {
        live.edit(item.id) { entry in
            let load = entry.load ?? item.setup.load(selected: Weight(hundredths: 0, unit: item.setup.unit))
            entry.load = load.with(bands: picked, isHelping: isHelping)
        }
    }
}

/// Plates for each side, with − and + for every size (S25).
private struct PlateEditor: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let live: LiveModel
    let exercise: SessionExercise
    let item: LiveSet
    @State private var typesBar = false
    @State private var typedBar = ""
    /// Three in a row, and fewer with large text.
    @ScaledMetric(relativeTo: .subheadline) private var cell = 92.0

    private var unit: WeightUnit { item.setup.unit }
    private var unitName: String { unit == .lb ? "pound" : "kilogram" }

    var body: some View {
        let made = item.setup.plates(for: item.entry.load)
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center) {
                    number
                    Spacer(minLength: 12)
                    words(made.plates, .trailing).multilineTextAlignment(.trailing)
                }
                VStack(alignment: .leading, spacing: 4) {
                    number
                    words(made.plates, .leading)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(item.name) total")
            .accessibilityValue([item.weight ?? "0 \(unit.rawValue)", item.detail].compactMap(\.self).joined(separator: ", "))
            drawing(made.plates)
            if !made.isExact {
                Label("No plates make this weight exactly.", systemImage: "exclamationmark.triangle.fill")
                    .font(.flexFootnote)
                    .foregroundStyle(Theme.warningText)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(item.setup.loading == .bothSides ? "Plates per side" : "Plates").font(.flexHeadline).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("Reset") { live.setPlates([], of: item.id) }
                        .buttonStyle(.plain)
                        .font(.flexSubheadline)
                        .foregroundStyle(made.plates.isEmpty ? Theme.textSecondary : Theme.accentText)
                        .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                        .contentShape(.rect)
                        .disabled(made.plates.isEmpty)
                        .accessibilityHint("Takes every plate off")
                }
                .frame(height: 28)
                if item.setup.loading == .bothSides {
                    Text("Each tap changes both sides").font(.flexFootnote).foregroundStyle(Theme.textSecondary)
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: cell), spacing: 8)], spacing: 8) {
                ForEach(sizes(on: made.plates), id: \.self) { size in
                    plate(size, count: made.plates.count { $0 == size }, all: made.plates)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { menus }
                VStack(alignment: .leading, spacing: 4) { menus }
            }
        }
        .alert("Bar weight", isPresented: $typesBar) {
            TextField("Bar weight in \(unit.rawValue)", text: $typedBar).keyboardType(.decimalPad)
            Button("Cancel", role: .cancel) {}
            Button("Set") {
                guard let bar = Weight(text: typedBar.replacingOccurrences(of: ",", with: "."), unit: unit), bar.hundredths >= 0 else { return }
                live.editPlates(of: exercise, set: item.id) { $0.bar = bar }
            }
        }
    }

    /// This gym's plates, and any others that are on already.
    private func sizes(on bar: [Int]) -> [Int] { Set(item.setup.plates + bar).sorted(by: >) }

    private var number: some View {
        HStack(alignment: .lastTextBaseline, spacing: 4) {
            Text(item.entry.load?.selected.text ?? "0")
                .font(.flexSet)
                .foregroundStyle(Theme.text)
                .contentTransition(reduceMotion ? .identity : .numericText())
            Text(unit.rawValue).font(.flexSubheadline).foregroundStyle(Theme.textSecondary)
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: item.entry.load)
        .lineLimit(1)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// "115 lb / side", and below it the bar, the machine and any band.
    private func words(_ plates: [Int], _ side: HorizontalAlignment) -> some View {
        let sum = "\(Weight(hundredths: plates.reduce(0, +), unit: unit).text) \(unit.rawValue)"
        let more = item.entry.load?.parts?.stack == nil
            ? item.setup.bar.map { "\($0.converted(to: unit).text) \(unit.rawValue) bar" }
            : item.detail?.components(separatedBy: " · ").dropFirst().joined(separator: " · ")
        return VStack(alignment: side, spacing: 2) {
            Text(item.setup.loading == .bothSides ? "\(sum) / side" : "\(sum) of plates").font(.flexHeadline).foregroundStyle(Theme.text)
            if let more, !more.isEmpty { Text(more).font(.flexFootnote).foregroundStyle(Theme.textSecondary) }
        }
    }

    private func drawing(_ plates: [Int]) -> some View {
        let onBar = plates.reduce(0, +) * item.setup.loading.count + (item.setup.bar?.converted(to: unit).hundredths ?? 0)
        return BarbellView(plates: plates, unit: unit, total: Weight(hundredths: onBar, unit: unit))
            .frame(height: 156)
            .overlay(alignment: .topLeading) {
                Text(item.setup.loading == .bothSides ? "One side" : item.setup.loading.title).textCase(.uppercase).font(.flexTab).foregroundStyle(Theme.textSecondary).padding(12)
            }
            .overlay(alignment: .bottomLeading) {
                Text(PlateStack.summary(plates, unit: unit) ?? "Empty sleeve").font(.flexFootnote).monospacedDigit().foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: 88, alignment: .leading) // clear of a full bar
                    .padding(12)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .background(Theme.background, in: .rect(cornerRadius: 16))
            .clipShape(.rect(cornerRadius: 16))
            .accessibilityHidden(true) // the total and the counts say it
    }

    private func plate(_ size: Int, count: Int, all: [Int]) -> some View {
        let name = Weight(hundredths: size, unit: unit).text, isOn = count > 0
        return VStack(spacing: 0) {
            HStack(spacing: 6) {
                Circle().strokeBorder(Theme.plate(PlateLook(size: size, unit: unit)), lineWidth: 5).frame(width: 17, height: 17)
                Text("\(name) \(unit.rawValue)").font(.flexSubheadlineMedium).foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .accessibilityHidden(true)
            HStack(spacing: 0) {
                button("minus", "Remove \(name) \(unitName) plate", isOn: isOn, isLit: false) {
                    var plates = all
                    if let index = plates.firstIndex(of: size) { plates.remove(at: index) }
                    live.setPlates(plates, of: item.id)
                }
                Spacer(minLength: 0)
                button("plus", "Add \(name) \(unitName) plate", isOn: all.count < 20, isLit: isOn) { live.setPlates(all + [size], of: item.id) }
            }
            .overlay {
                Text("\(count)")
                    .font(.flexHeadline)
                    .monospacedDigit()
                    .foregroundStyle(isOn ? Theme.text : Theme.textSecondary)
                    .contentTransition(reduceMotion ? .identity : .numericText(value: Double(count)))
                    .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: count)
                    .allowsHitTesting(false)
                    .accessibilityLabel("\(name) \(unitName) plates")
                    .accessibilityValue("\(count)")
            }
            .padding(.horizontal, 2)
            .padding(.bottom, 2)
        }
        .background(Theme.accent.opacity(isOn ? 0.1 : 0), in: .rect(cornerRadius: 14))
        .background(Theme.surfaceRaised, in: .rect(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.accentText.opacity(isOn ? 0.45 : 0), lineWidth: 1) }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func button(_ symbol: String, _ label: String, isOn: Bool, isLit: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isLit ? Theme.onAccent : !isOn ? Theme.textSecondary.opacity(0.6) : symbol == "plus" ? Theme.accentText : Theme.text)
                .frame(width: 32, height: 32)
                .background(isLit && isOn ? Theme.accent : Theme.surfaceSelected.opacity(isOn ? 0.5 : 0.2), in: .circle)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!isOn)
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private var menus: some View {
        if item.setup.kind == .barbell {
            Menu {
                ForEach(Bar.allCases, id: \.self) { bar in
                    let weight = bar.usualWeight(unit)
                    Button("\(bar.title), \(weight.text) \(unit.rawValue)") {
                        live.editPlates(of: exercise, set: item.id) { $0.bar = weight }
                    }
                }
                Button("Another weight…") {
                    typedBar = ""
                    typesBar = true
                }
            } label: {
                menuLabel("Bar", item.setup.bar.map { "\($0.text) \($0.unit.rawValue)" } ?? "None")
            }
        }
        Menu {
            ForEach(PlateLoading.allCases, id: \.self) { loading in
                Button(loading.title) { live.editPlates(of: exercise, set: item.id) { $0.loading = loading } }
            }
        } label: {
            menuLabel("Plates go on", item.setup.loading.title.lowercased())
        }
    }

    private func menuLabel(_ name: String, _ value: String) -> some View {
        HStack(spacing: 6) {
            Text(name).foregroundStyle(Theme.textSecondary)
            Text(value).foregroundStyle(Theme.accentText)
            Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(Theme.accentText).accessibilityHidden(true)
        }
        .font(.flexSubheadlineMedium)
        .frame(minHeight: 44)
        .contentShape(.rect)
    }
}

/// The user's bands, and whether they add weight or take it away (S50).
struct BandPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage("weightUnit") private var unit = WeightUnit.lb
    let onPick: ([Equipment], Bool) -> Void
    @State private var picked: Set<String>
    @State private var isHelping: Bool
    @State private var name = ""
    @State private var resistance = ""
    @State private var error: String?

    init(load: Load?, kind: EquipmentKind, onPick: @escaping ([Equipment], Bool) -> Void) {
        self.onPick = onPick
        _picked = State(initialValue: Self.names(in: load))
        _isHelping = State(initialValue: Self.isHelping(load, kind: kind))
    }

    static func names(in load: Load?) -> Set<String> {
        Set(load?.parts?.band?.components(separatedBy: " + ") ?? [])
    }

    /// A band helps with bodyweight work, such as a pull-up, unless the user says it does not.
    static func isHelping(_ load: Load?, kind: EquipmentKind) -> Bool {
        // Sets saved before the choice was stored only have the resistance.
        load?.parts?.bandHelps ?? load?.parts?.bandResistance.map { $0 < 0 } ?? (kind == .bodyweight)
    }

    /// The color a band is named after.
    static func color(_ name: String) -> Color {
        let colors: [(String, Color)] = [
            ("red", .red), ("orange", .orange), ("yellow", .yellow), ("green", .green), ("blue", .blue), ("purple", .purple),
            ("pink", .pink), ("black", .black), ("white", .white), ("brown", .brown), ("gray", .gray), ("grey", .gray),
        ]
        return colors.first { name.lowercased().contains($0.0) }?.1 ?? Theme.textSecondary
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("The band", selection: $isHelping) {
                        Text("Helps").tag(true)
                        Text("Adds weight").tag(false)
                    }
                    .pickerStyle(.segmented)
                    ForEach(model.bands) { band in
                        Button {
                            if picked.remove(band.name) == nil { picked.insert(band.name) }
                        } label: {
                            HStack(spacing: 12) {
                                Circle().fill(Self.color(band.name)).frame(width: 14, height: 14)
                                    .overlay { Circle().strokeBorder(Theme.border, lineWidth: 1) }
                                Text(band.name).foregroundStyle(Theme.text)
                                Spacer(minLength: 0)
                                if let weight = band.baseWeight { Text("\(weight.text) \(weight.unit.rawValue)").foregroundStyle(Theme.textSecondary) }
                                if picked.contains(band.name) {
                                    Image(systemName: "checkmark").foregroundStyle(Theme.accentText).accessibilityHidden(true)
                                }
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(picked.contains(band.name) ? .isSelected : [])
                        .swipeActions { Button("Remove") { remove(band) }.tint(Theme.error) }
                        .accessibilityAction(named: "Remove") { remove(band) }
                    }
                }
                .listRowBackground(Theme.surface)
                Section {
                    TextField("Color, such as Red", text: $name).accessibilityLabel("Band color")
                    FieldRow(title: "Resistance (\(unit.rawValue))") {
                        TextField("Optional", text: $resistance)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .accessibilityLabel("Band resistance in \(unit.rawValue)")
                    }
                    Button("Add band", action: add)
                        .foregroundStyle(canAdd ? Theme.accentText : Theme.textSecondary)
                        .disabled(!canAdd)
                } header: {
                    Text("New band").foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
            }
            .flexList()
            .navigationTitle("Bands")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Use bands") {
                        onPick(model.bands.filter { picked.contains($0.name) }, isHelping)
                        dismiss()
                    }
                }
            }
        }
        .flexStyle()
        .errorAlert($error)
    }

    private var trimmed: String {
        name.replacingOccurrences(of: "+", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var typedWeight: Weight? {
        Weight(text: resistance.replacingOccurrences(of: ",", with: "."), unit: unit).flatMap { $0.hundredths > 0 ? $0 : nil }
    }

    private var canAdd: Bool {
        let isTaken = model.bands.contains { $0.name.localizedCaseInsensitiveCompare(trimmed) == .orderedSame }
        return !trimmed.isEmpty && !isTaken && (resistance.isEmpty || typedWeight != nil)
    }

    /// Hides the band. Past sets keep its name.
    private func remove(_ band: Equipment) {
        var archived = band
        archived.archivedAt = .now
        do {
            try model.save(archived)
            picked.remove(band.name)
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func add() {
        let band = Equipment(kind: .band, name: trimmed, baseWeight: typedWeight)
        do {
            try model.save(band)
            picked.insert(band.name)
            name = ""
            resistance = ""
        } catch {
            self.error = error.localizedDescription
        }
    }
}
