import SwiftUI
import SwiftData

struct TripDetailView: View {
    @Bindable var trip: Trip

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var collapsed: Set<String> = []
    @State private var editingItem: PackingItem?
    @State private var renaming = false
    @State private var showingReminder = false
    @State private var confirmingDelete = false
    @State private var showingAddItem = false
    @State private var showingDates = false
    @State private var showingDestinations = false
    @AppStorage("tripGrouping") private var grouping: TripGrouping = .category
    @Query(sort: \Bag.order) private var bags: [Bag]
    @State private var packingBag: Bag?
    @State private var addingBag = false
    @State private var essentialsMessage: String?
    @Query(sort: \EssentialItem.createdAt) private var essentials: [EssentialItem]
    @State private var lastCategory = ItemCategory.clothes.rawValue
    @Environment(Entitlements.self) private var entitlements
    /// The user's own trip types (presets don't count toward the free limit).
    @Query(filter: #Predicate<SavedTripType> { $0.presetKey == nil }) private var savedTypes: [SavedTripType]
    @Query(sort: \CustomCategory.createdAt) private var customCategories: [CustomCategory]

    private var catalog: CategoryCatalog { CategoryCatalog(custom: customCategories) }
    @State private var showingSaveType = false
    @State private var saveTypeName = ""
    @State private var showingPaywall = false
    @State private var changingIcon: CategoryOption?

    private static let titleRowID = "trip-title"

    var body: some View {
        ScrollViewReader { proxy in
            List {
                EditableTitle(name: $trip.name, isEditing: $renaming,
                              placeholder: "Trip name", hint: "Renames the trip")
                    .id(Self.titleRowID)
                    .pageTitleRow()

                ProgressHeader(trip: trip, onReset: resetAll)
                    .listRowInsets(EdgeInsets(top: Space.s, leading: 0, bottom: Space.s, trailing: 0))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)

                if trip.items.isEmpty {
                    Text("Tap + below to start your list.")
                        .font(.appSubhead)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Space.xl)
                        .listRowBackground(Color.clear)
                }

                if !trip.items.isEmpty {
                    Picker("Group by", selection: $grouping.animation(reduceMotion ? nil : .snappy)) {
                        Text("By category").tag(TripGrouping.category)
                        Text("By bag").tag(TripGrouping.bag)
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets(top: Space.xs, leading: 0, bottom: Space.xs, trailing: 0))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)

                    switch grouping {
                    case .category: categorySections
                    case .bag: bagSections
                    }
                }
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(Space.l)
            .scrollDismissesKeyboard(.interactively)
            .pageBackground()
            .inlinePageTitle(trip.name)
            .onChange(of: renaming) { _, isRenaming in
                // Rename from the menu can start with the title scrolled away, so bring it back.
                guard isRenaming else { return }
                withAnimation(reduceMotion ? nil : .snappy) { proxy.scrollTo(Self.titleRowID, anchor: .top) }
            }
        }
        .addItemDestination(trip.name) { showingAddItem = true }
        .sheet(isPresented: $showingAddItem) {
            AddItemSheet(initialCategory: lastCategory) { item in
                lastCategory = item.categoryKey
                withAnimation(reduceMotion ? nil : .snappy) {
                    trip.addItem(item.name, categoryKey: item.categoryKey, quantity: item.quantity)
                    collapsed.remove(catalog.resolvedKey(item.categoryKey))
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) { menu }
        }
        .sheet(item: $editingItem) { item in
            EditItemSheet(item: item)
        }
        .categoryIconSheet($changingIcon)
        .sheet(isPresented: $showingReminder) {
            ReminderSheet(trip: trip)
        }
        .sheet(isPresented: $showingDates) {
            TripDatesSheet(trip: trip)
        }
        .sheet(isPresented: $showingDestinations) {
            TripDestinationsSheet(trip: trip)
        }
        .sheet(item: $packingBag) { bag in
            BagPackingSheet(trip: trip, bag: bag)
        }
        .sheet(isPresented: $addingBag) {
            BagEditorSheet(bag: nil)
        }
        .alert(essentialsMessage ?? "", isPresented: Binding(get: { essentialsMessage != nil },
                                                             set: { if !$0 { essentialsMessage = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .alert("Save as trip type", isPresented: $showingSaveType) {
            TextField("Trip type name", text: $saveTypeName)
            Button("Cancel", role: .cancel) {}
            Button("Save", action: saveAsTripType)
        } message: {
            Text("Start new trips from this list. Items are saved unchecked.")
        }
        .sheet(isPresented: $showingPaywall) {
            ProPaywallView()
        }
        .confirmationDialog("Delete this trip?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete \(trip.name)", role: .destructive) {
                ReminderScheduler.cancel(for: trip)
                dismiss()
                context.delete(trip)
            }
        } message: {
            Text("Its checklist and reminder will be removed.")
        }
        .sensoryFeedback(.success, trigger: trip.isFullyPacked) { _, isPacked in isPacked }
    }

    private var menu: some View {
        Menu {
            Button { showingReminder = true } label: {
                Label(trip.packBy == nil ? "Set reminder" : "Edit reminder", systemImage: "bell")
            }
            Button { showingDates = true } label: {
                Label(trip.date == nil ? "Add dates" : "Edit dates", systemImage: "calendar")
            }
            Button { showingDestinations = true } label: {
                Label(trip.destinations.isEmpty ? "Add destination" : "Edit destinations",
                      systemImage: "mappin.and.ellipse")
            }
            Button(action: addEssentials) { Label("Add essentials", systemImage: "star") }
                .disabled(essentials.isEmpty)
            Button { renaming = true } label: { Label("Rename", systemImage: "pencil") }
            Button(action: resetAll) { Label("Uncheck all", systemImage: "arrow.counterclockwise") }
                .disabled(trip.packedCount == 0)
            Button(action: startSaveAsTripType) { Label("Save as trip type", systemImage: "square.stack") }
                .disabled(trip.items.isEmpty)
            Divider()
            Button(role: .destructive) { confirmingDelete = true } label: { Label("Delete trip", systemImage: "trash") }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 17, weight: .semibold))
        }
        .accessibilityLabel("Trip options")
    }

    // MARK: Sections

    private var categorySections: some View {
        ForEach(catalog.used(by: trip.items)) { category in
            Section {
                if !collapsed.contains(category.key) {
                    ForEach(trip.items(in: category.key, catalog: catalog)) { item in itemRow(item) }
                }
            } header: {
                CategoryHeader(category: category,
                               items: catalog.items(trip.items, in: category.key),
                               isCollapsed: collapsed.contains(category.key),
                               onChangeIcon: { changingIcon = category }) {
                    toggleCollapsed(category.key)
                }
            }
        }
    }

    /// Each of the user's bags in their order, with an Add items row, then whatever is in no bag.
    @ViewBuilder
    private var bagSections: some View {
        if bags.isEmpty {
            NoBagsCard { addingBag = true }
        } else {
            ForEach(bags) { bag in
                let key = "bag-\(bag.uuid.uuidString)"
                let contents = trip.items(inBag: bag)
                Section {
                    if !collapsed.contains(key) {
                        ForEach(contents) { item in itemRow(item) }
                        AddToBagRow(bagName: bag.displayName,
                                    shareText: contents.isEmpty ? nil : trip.contentsText(of: bag)) {
                            packingBag = bag
                        }
                    }
                } header: {
                    BagSectionHeader(title: bag.displayName, symbol: bag.kind.symbol, items: contents,
                                     isCollapsed: collapsed.contains(key)) {
                        toggleCollapsed(key)
                    }
                }
            }

            let loose = trip.items(inBag: nil)
            if !loose.isEmpty {
                Section {
                    if !collapsed.contains(Self.looseKey) {
                        ForEach(loose) { item in itemRow(item) }
                    }
                } header: {
                    BagSectionHeader(title: "Not in a bag", symbol: "tray", items: loose,
                                     isCollapsed: collapsed.contains(Self.looseKey)) {
                        toggleCollapsed(Self.looseKey)
                    }
                }
            }
        }
    }

    private static let looseKey = "bag-none"

    private func itemRow(_ item: PackingItem) -> some View {
        ItemRow(item: item, onToggle: { toggle(item) }, onEdit: { editingItem = item })
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) { delete(item) } label: {
                    Label("Delete", systemImage: "trash")
                }
                .tint(Theme.danger)
            }
            .swipeActions(edge: .leading) {
                Button { editingItem = item } label: {
                    Label("Edit", systemImage: "pencil")
                }
                .tint(Theme.accent)
            }
    }

    private func toggleCollapsed(_ key: String) {
        withAnimation(reduceMotion ? nil : .snappy) {
            if collapsed.contains(key) {
                collapsed.remove(key)
            } else {
                collapsed.insert(key)
            }
        }
    }

    // MARK: Actions

    private func toggle(_ item: PackingItem) {
        withAnimation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.2)) {
            item.isPacked.toggle()
        }
    }

    private func delete(_ item: PackingItem) {
        withAnimation {
            trip.items.removeAll { $0 == item }
            context.delete(item)
        }
    }

    private func addEssentials() {
        var added = 0
        withAnimation(reduceMotion ? nil : .snappy) { added = trip.addEssentials(essentials) }
        essentialsMessage = added == 0
            ? "All your essentials are already on this list."
            : "Added \(added) essential\(added == 1 ? "" : "s")."
    }

    /// Free users get one saved trip type; more needs Pro.
    private func startSaveAsTripType() {
        guard SavedTripType.canSaveAnother(existingCount: savedTypes.count, isPro: entitlements.isPro) else {
            showingPaywall = true
            return
        }
        saveTypeName = trip.name
        showingSaveType = true
    }

    private func saveAsTripType() {
        let name = saveTypeName.trimmingCharacters(in: .whitespaces)
        context.insert(SavedTripType.make(from: trip, name: name.isEmpty ? trip.name : name))
        essentialsMessage = "Saved. Pick it under Your trip types when you create a new trip."
    }

    private func resetAll() {
        withAnimation(reduceMotion ? nil : .snappy) { trip.uncheckAll() }
    }
}

// MARK: - Title

/// A name shown as the page title (a trip's, or a trip list's). Tap it to rename in place; the check
/// saves the name. Leaving the field any other way (scrolling, tapping elsewhere) keeps the old name.
struct EditableTitle: View {
    @Binding var name: String
    @Binding var isEditing: Bool
    /// Shown in the empty field, such as "Trip name".
    let placeholder: String
    /// What tapping the title does, for VoiceOver, such as "Renames the trip".
    let hint: String

    @State private var draft = ""
    @FocusState private var focused: Bool

    private var trimmed: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        Group {
            if isEditing {
                HStack(spacing: Space.s) {
                    TextField(placeholder, text: $draft)
                        .font(.appDisplay)
                        .foregroundStyle(Theme.textPrimary)
                        .tint(Theme.accent)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                        .focused($focused)
                        .onSubmit(save)
                    Button(action: save) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(trimmed.isEmpty ? Theme.textTertiary : Theme.accent)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(trimmed.isEmpty)
                    .accessibilityLabel("Save name")
                }
                .onAppear { draft = name }
                .task { focused = true }
            } else {
                Text(name)
                    .font(.appDisplay)
                    .foregroundStyle(Theme.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture { isEditing = true }
                    .accessibilityAddTraits([.isHeader, .isButton])
                    .accessibilityHint(hint)
                    .accessibilityAction { isEditing = true }
            }
        }
        .onChange(of: focused) { _, isFocused in
            if !isFocused { isEditing = false }
        }
    }

    private func save() {
        if !trimmed.isEmpty { name = trimmed }
        isEditing = false
    }
}

// MARK: - Progress header

struct ProgressHeader: View {
    let trip: Trip
    var onReset: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            if trip.destinationSubtitle != nil || trip.longDateText != nil {
                VStack(alignment: .leading, spacing: 2) {
                    if let places = trip.destinationSubtitle {
                        Text(places)
                            .font(.appSubheadStrong)
                            .foregroundStyle(Theme.textPrimary)
                            .accessibilityLabel("Destination: \(places)")
                    }
                    if let dateText = trip.longDateText {
                        Text(dateText)
                            .font(.appSubhead)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }

            HStack(alignment: .firstTextBaseline) {
                if trip.isFullyPacked {
                    HStack(spacing: Space.s) {
                        Image(systemName: "checkmark.seal.fill")
                            .symbolEffect(.bounce, value: trip.isFullyPacked)
                        Text("All packed")
                    }
                    .font(.appTitle)
                    .foregroundStyle(Theme.accentText)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                } else {
                    Text(trip.items.isEmpty ? "Nothing to pack yet" : "\(trip.packedCount) of \(trip.items.count) packed")
                        .font(.appTitle)
                        .foregroundStyle(Theme.textPrimary)
                        .contentTransition(.numericText())
                }
                Spacer()
                Text("\(Int((trip.progress * 100).rounded()))%")
                    .font(.inter(15, .medium, relativeTo: .subheadline))
                    .foregroundStyle(Theme.textSecondary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }

            ProgressBar(value: trip.progress)

            if trip.isFullyPacked {
                Text("You're ready to go. Have a great trip.")
                    .font(.appSubhead)
                    .foregroundStyle(Theme.textSecondary)
            }

            if trip.packBy != nil || trip.packedCount > 0 {
                HStack(spacing: Space.m) {
                    if let packBy = trip.packBy {
                        HStack(spacing: Space.xs + 2) {
                            Image(systemName: "bell")
                            Text("Pack by \(packBy.formatted(.dateTime.month(.abbreviated).day().hour().minute()))")
                        }
                        .font(.inter(13, relativeTo: .footnote))
                        .foregroundStyle(packBy < .now ? Theme.dangerText : Theme.textSecondary)
                    }
                    Spacer()
                    if trip.packedCount > 0 {
                        Button(action: onReset) {
                            HStack(spacing: Space.xs + 2) {
                                Image(systemName: "arrow.counterclockwise")
                                Text("Reset")
                            }
                        }
                        .buttonStyle(SoftButtonStyle())
                        .accessibilityHint("Unchecks every item")
                    }
                }
                .padding(.top, Space.xs)
            }
        }
        .card(padding: CardRowMetrics.contentInset,
              fill: trip.isFullyPacked ? Theme.accentSoft : Theme.surface,
              stroke: trip.isFullyPacked ? Theme.accentLine : Theme.border)
        .animation(.spring(duration: 0.4), value: trip.isFullyPacked)
        .animation(.snappy, value: trip.packedCount)
    }
}

// MARK: - Category header

/// A category's heading in a trip. The icon changes the category's icon; the rest collapses the section.
struct CategoryHeader: View {
    let category: CategoryOption
    let items: [PackingItem]
    let isCollapsed: Bool
    var onChangeIcon: () -> Void
    var onToggle: () -> Void

    private var packed: Int { items.filter(\.isPacked).count }

    var body: some View {
        HStack(spacing: Space.m) {
            CategoryIconButton(category: category, action: onChangeIcon)
            Button(action: onToggle) {
                HStack(spacing: Space.m) {
                    Text(category.title)
                        .font(.appSection)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Text("\(packed)/\(items.count) packed")
                        .font(.inter(15, .medium, relativeTo: .subheadline))
                        .foregroundStyle(packed == items.count ? Theme.accentText : Theme.textSecondary)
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
            .accessibilityLabel("\(category.title), \(packed) of \(items.count) packed")
            .accessibilityHint(isCollapsed ? "Expands section" : "Collapses section")
        }
        .textCase(nil)
        .categoryHeaderInsets()
    }
}

extension View {
    /// Starts a category header's icon on the same vertical line as the rows' content below it.
    func categoryHeaderInsets() -> some View {
        listRowInsets(EdgeInsets(top: Space.s, leading: CardRowMetrics.contentInset,
                                 bottom: Space.s, trailing: CardRowMetrics.contentInset))
    }
}
