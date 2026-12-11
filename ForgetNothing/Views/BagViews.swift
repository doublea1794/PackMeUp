import SwiftUI
import SwiftData

// MARK: - Account > Bags

/// The user's own bags, set up once. Trips use them to sort items by bag.
struct BagsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Bag.order) private var bags: [Bag]

    @State private var addingBag = false
    @State private var editing: Bag?
    @State private var deleting: Bag?

    var body: some View {
        List {
            PageTitle(text: "Bags")

            Text("Save the bags you travel with. On a trip, switch to By bag to put items into them, see what's in each one, and share a bag's list if it goes missing.")
                .font(.appSubhead)
                .foregroundStyle(Theme.textSecondary)
                .pageIntroRow()

            Section {
                ForEach(bags) { bag in
                    Button { editing = bag } label: {
                        BagRowLabel(bag: bag, showsEditCue: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Edits this bag")
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) { delete(bag) } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .tint(Theme.danger)
                    }
                }
                .onMove { source, offset in Bag.reorder(bags, from: source, to: offset) }

                Button { addingBag = true } label: {
                    HStack(spacing: Space.m) {
                        CategoryChip(symbol: "plus", size: 32)
                        Text("Add a bag")
                            .font(.appBody)
                            .foregroundStyle(Theme.accentText)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } footer: {
                if bags.count > 1 {
                    Text("Touch and hold a bag to reorder. Trips list bags in this order.")
                        .font(.appCaption)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .listRowBackground(Theme.surface)
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(Space.l)
        .pageBackground()
        .inlinePageTitle("Bags")
        .sheet(isPresented: $addingBag) { BagEditorSheet(bag: nil) }
        .sheet(item: $editing) { BagEditorSheet(bag: $0) }
        .confirmationDialog(deleting.map { "Delete \($0.displayName)?" } ?? "",
                            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible, presenting: deleting) { bag in
            Button("Delete \(bag.displayName)", role: .destructive) {
                withAnimation { context.delete(bag) }
            }
        } message: { bag in
            let count = bag.items.count
            Text(count == 1 ? "The item in it stays on its trip, in no bag."
                            : "The \(count) items in it stay on their trips, in no bag.")
        }
    }

    /// An empty bag goes straight away; one holding items asks first.
    private func delete(_ bag: Bag) {
        if bag.items.isEmpty {
            withAnimation { context.delete(bag) }
        } else {
            deleting = bag
        }
    }
}

/// A bag's icon, name and kind with its measurements, for lists of bags.
struct BagRowLabel: View {
    let bag: Bag
    /// Adds the pencil that says tapping the row edits it.
    var showsEditCue = false

    var body: some View {
        HStack(spacing: Space.m) {
            CategoryChip(symbol: bag.kind.symbol, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(bag.displayName)
                    .font(.appBody)
                    .foregroundStyle(Theme.textPrimary)
                let summary = bag.summary()
                if !summary.isEmpty {
                    Text(summary)
                        .font(.appCaption)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            Spacer(minLength: 0)
            if showsEditCue {
                Image(systemName: "pencil")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 48)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

extension Bag {
    /// Moves bags in the user's list and renumbers them, as a list's drag to reorder does.
    static func reorder(_ bags: [Bag], from source: IndexSet, to offset: Int) {
        var reordered = bags
        reordered.move(fromOffsets: source, toOffset: offset)
        for (index, bag) in reordered.enumerated() { bag.order = index }
    }
}

// MARK: - Add or edit a bag

/// Name, kind, and optional size and empty weight, in the units the user's region uses.
struct BagEditorSheet: View {
    let bag: Bag?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Bag.order) private var bags: [Bag]

    @State private var name: String
    @State private var kind: BagKind
    @State private var length: String
    @State private var width: String
    @State private var depth: String
    @State private var weight: String
    /// The measurements as first shown, so an untouched field keeps its exact stored value
    /// (inches shown rounded would otherwise drift a little each save).
    private let initial: [String]
    @FocusState private var focus: Field?

    private enum Field: Hashable { case name, length, width, depth, weight }

    init(bag: Bag?) {
        self.bag = bag
        _name = State(initialValue: bag?.name ?? "")
        _kind = State(initialValue: bag?.kind ?? .carryOn)
        let shown = [bag?.lengthCm, bag?.widthCm, bag?.depthCm].map { cm in
            cm.map { LuggageUnits.number(LuggageUnits.displayLength(cm: $0)) } ?? ""
        }
        let weightShown = bag?.emptyWeightGrams.map { LuggageUnits.number(LuggageUnits.displayWeight(grams: $0)) } ?? ""
        _length = State(initialValue: shown[0])
        _width = State(initialValue: shown[1])
        _depth = State(initialValue: shown[2])
        _weight = State(initialValue: weightShown)
        initial = shown + [weightShown]
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("", text: $name, prompt: Text(kind.title).foregroundStyle(Theme.textTertiary))
                        .font(.appBody)
                        .textInputAutocapitalization(.words)
                        .focused($focus, equals: .name)
                        .submitLabel(.done)
                        .accessibilityLabel("Bag name")
                } header: {
                    SectionLabel("Name")
                }
                .listRowBackground(Theme.surface)

                Section {
                    ForEach(BagKind.allCases) { option in
                        Button { kind = option } label: { kindRow(option) }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(kind == option ? [.isSelected, .isButton] : .isButton)
                    }
                } header: {
                    SectionLabel("Kind")
                }
                .listRowBackground(Theme.surface)

                Section {
                    HStack(spacing: Space.s) {
                        Text("Size")
                        Spacer(minLength: Space.s)
                        measurementField($length, .length, label: "Length")
                        Text("×").foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
                        measurementField($width, .width, label: "Width")
                        Text("×").foregroundStyle(Theme.textSecondary).accessibilityHidden(true)
                        measurementField($depth, .depth, label: "Depth")
                        unitLabel(LuggageUnits.lengthSymbol())
                    }
                    HStack(spacing: Space.s) {
                        Text("Empty weight")
                        Spacer(minLength: Space.s)
                        measurementField($weight, .weight, label: "Empty weight")
                        unitLabel(LuggageUnits.weightSymbol())
                    }
                } header: {
                    SectionLabel("Size and weight")
                } footer: {
                    Text("Optional. Measure the outside, wheels and handles included. Handy for checking an airline's limits.")
                        .font(.appCaption)
                        .foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
            }
            .pageBackground()
            .navigationTitle(bag == nil ? "New bag" : "Edit bag")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.textPrimary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) {
                        Text("Save").foregroundStyle(Theme.onAccent)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                }
            }
        }
        .foregroundStyle(Theme.textPrimary)
        .tint(Theme.accentText)
        .presentationBackground(Theme.background)
        .presentationDetents([.large])
    }

    private func kindRow(_ option: BagKind) -> some View {
        HStack(spacing: Space.m) {
            CategoryChip(symbol: option.symbol, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(option.title)
                    .font(.appBody)
                    .foregroundStyle(Theme.textPrimary)
                Text(option.detail)
                    .font(.appCaption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "checkmark")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.accentText)
                .opacity(kind == option ? 1 : 0)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }

    private func measurementField(_ text: Binding<String>, _ field: Field, label: String) -> some View {
        TextField("", text: text, prompt: Text("–").foregroundStyle(Theme.textTertiary))
            .font(.appBody)
            // Numbers with a return key, which steps to the next field. (A decimal pad has no return
            // key, and the Done button a keyboard toolbar adds floats over the last field.)
            .keyboardType(.numbersAndPunctuation)
            .submitLabel(field == .weight ? .done : .next)
            .onSubmit { focus = Self.field(after: field) }
            .multilineTextAlignment(.center)
            .monospacedDigit()
            .focused($focus, equals: field)
            .frame(width: 52, height: 36)
            .background(Theme.surfaceMuted, in: RoundedRectangle(cornerRadius: Radius.chip, style: .continuous))
            .accessibilityLabel(field == .weight
                                ? "\(label) in \(LuggageUnits.weightSymbol() == "kg" ? "kilograms" : "pounds")"
                                : "\(label) in \(LuggageUnits.lengthSymbol() == "cm" ? "centimeters" : "inches")")
    }

    private static func field(after field: Field) -> Field? {
        switch field {
        case .name: nil
        case .length: .width
        case .width: .depth
        case .depth: .weight
        case .weight: nil
        }
    }

    private func unitLabel(_ symbol: String) -> some View {
        Text(symbol)
            .font(.appSubhead)
            .foregroundStyle(Theme.textSecondary)
            .frame(minWidth: 22, alignment: .leading)
            .accessibilityHidden(true)
    }

    private func save() {
        let target: Bag
        if let bag {
            target = bag
        } else {
            target = Bag(name: "", kind: kind, order: (bags.map(\.order).max() ?? -1) + 1)
            context.insert(target)
        }
        target.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        target.kind = kind
        // A field left as it was shown keeps its stored value exactly.
        if length != initial[0] { target.lengthCm = LuggageUnits.parse(length).map { LuggageUnits.centimeters(fromDisplay: $0) } }
        if width != initial[1] { target.widthCm = LuggageUnits.parse(width).map { LuggageUnits.centimeters(fromDisplay: $0) } }
        if depth != initial[2] { target.depthCm = LuggageUnits.parse(depth).map { LuggageUnits.centimeters(fromDisplay: $0) } }
        if weight != initial[3] { target.emptyWeightGrams = LuggageUnits.parse(weight).map { LuggageUnits.grams(fromDisplay: $0) } }
        dismiss()
    }
}

// MARK: - A trip, by bag

/// How a trip's checklist is grouped.
enum TripGrouping: String {
    case category, bag
}

/// Heading for one bag in a trip, or for the items in no bag. Tap to collapse.
struct BagSectionHeader: View {
    let title: String
    let symbol: String
    let items: [PackingItem]
    let isCollapsed: Bool
    var onToggle: () -> Void

    private var packed: Int { items.filter(\.isPacked).count }

    private var countText: String {
        items.isEmpty ? "Empty" : "\(packed)/\(items.count) packed"
    }

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: Space.m) {
                CategoryChip(symbol: symbol, size: 30)
                Text(title)
                    .font(.appSection)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                Spacer(minLength: Space.s)
                Text(countText)
                    .font(.inter(15, .medium, relativeTo: .subheadline))
                    .foregroundStyle(!items.isEmpty && packed == items.count ? Theme.accentText : Theme.textSecondary)
                    .monospacedDigit()
                Image(systemName: "chevron.down")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .rotationEffect(.degrees(isCollapsed ? -90 : 0))
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(items.isEmpty ? "\(title), empty" : "\(title), \(packed) of \(items.count) packed")
        .accessibilityHint(isCollapsed ? "Expands section" : "Collapses section")
        .textCase(nil)
        .categoryHeaderInsets()
    }
}

/// The last row of a bag in a trip: opens the sheet that puts items into it, and, once the bag
/// holds something, shares its list (handy if the bag goes missing).
struct AddToBagRow: View {
    let bagName: String
    /// The bag's contents as text, or nil for no share button.
    var shareText: String?
    var action: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: action) {
                HStack(spacing: Space.m) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 24)
                    Text("Add items")
                        .font(.appBody)
                        .foregroundStyle(Theme.accentText)
                    Spacer(minLength: Space.s)
                }
                .padding(.leading, CardRowMetrics.contentInset)
                .frame(minHeight: CardRowMetrics.rowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add items to \(bagName)")

            if let shareText {
                ShareLink(item: shareText) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 15, weight: .medium))
                        Text("Share list")
                            .font(.appBody)
                    }
                    .foregroundStyle(Theme.accentText)
                    .padding(.horizontal, CardRowMetrics.contentInset)
                    .frame(minHeight: CardRowMetrics.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Share what's in \(bagName)")
            }
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Theme.surface)
        .listRowSeparatorTint(Theme.border)
    }
}

/// Shown on a trip, by bag, before the user has any bags.
struct NoBagsCard: View {
    var onAddBag: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(spacing: Space.m) {
                CategoryChip(symbol: BagKind.carryOn.symbol, size: 32)
                Text("Sort items into bags")
                    .font(.appHeadline)
                    .foregroundStyle(Theme.textPrimary)
            }
            Text("Add the bags you travel with, then put items into them to see what's in each one.")
                .font(.appSubhead)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Add a bag", action: onAddBag)
                .buttonStyle(SoftButtonStyle())
        }
        .card(padding: CardRowMetrics.contentInset)
        .listRowInsets(EdgeInsets(top: Space.s, leading: 0, bottom: Space.s, trailing: 0))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }
}

// MARK: - Put items into a bag

/// Pick several of a trip's items at once and put them into one bag. Items already in another bag
/// say so, and move.
struct BagPackingSheet: View {
    let trip: Trip
    let bag: Bag

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \CustomCategory.createdAt) private var customCategories: [CustomCategory]
    @State private var selected: Set<PersistentIdentifier> = []

    private var catalog: CategoryCatalog { CategoryCatalog(custom: customCategories) }
    /// Everything on the trip that isn't in this bag yet.
    private var candidates: [PackingItem] { trip.items.filter { $0.bag !== bag } }

    var body: some View {
        NavigationStack {
            List {
                if candidates.isEmpty {
                    Text("Everything on this trip is already in \(bag.displayName).")
                        .font(.appSubhead)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Space.xl)
                        .listRowBackground(Color.clear)
                }

                ForEach(catalog.used(by: candidates)) { category in
                    Section {
                        ForEach(catalog.items(candidates, in: category.key).sorted { $0.createdAt < $1.createdAt }) { item in
                            Button { toggle(item) } label: { row(item) }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(selected.contains(item.persistentModelID) ? [.isSelected, .isButton] : .isButton)
                        }
                    } header: {
                        HStack(spacing: Space.m) {
                            CategoryChip(symbol: category.symbol, size: 30)
                            Text(category.title)
                                .font(.appSection)
                                .foregroundStyle(Theme.textPrimary)
                        }
                        .textCase(nil)
                        .frame(minHeight: 44)
                        .categoryHeaderInsets()
                    }
                    .listRowBackground(Theme.surface)
                }
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(Space.l)
            .pageBackground()
            .navigationTitle("Add to \(bag.displayName)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.textPrimary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: add) {
                        Text(selected.isEmpty ? "Add" : "Add \(selected.count)")
                            .foregroundStyle(selected.isEmpty ? Theme.textTertiary : Theme.onAccent)
                            .contentTransition(.numericText())
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .disabled(selected.isEmpty)
                }
            }
        }
        .foregroundStyle(Theme.textPrimary)
        .tint(Theme.accentText)
        .presentationBackground(Theme.background)
        .presentationDetents([.large])
    }

    private func row(_ item: PackingItem) -> some View {
        let isOn = selected.contains(item.persistentModelID)
        return HStack(spacing: Space.m) {
            Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 22))
                .foregroundStyle(isOn ? Theme.accent : Theme.textTertiary)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: Space.s) {
                    Text(item.name)
                        .font(.appBody)
                        .foregroundStyle(Theme.textPrimary)
                    QuantityBadge(quantity: item.quantity)
                }
                if let current = item.bag {
                    Text("In \(current.displayName)")
                        .font(.appCaption)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func toggle(_ item: PackingItem) {
        let id = item.persistentModelID
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    private func add() {
        let moving = candidates.filter { selected.contains($0.persistentModelID) }
        withAnimation(.snappy) { trip.move(moving, to: bag) }
        dismiss()
    }
}
