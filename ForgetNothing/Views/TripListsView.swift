import SwiftUI
import SwiftData

/// The lists a new trip can start from: the four presets and the user's saved trip types.
struct TripListsView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<SavedTripType> { $0.presetKey != nil }, sort: \SavedTripType.createdAt)
    private var presets: [SavedTripType]
    @Query(filter: #Predicate<SavedTripType> { $0.presetKey == nil }, sort: \SavedTripType.createdAt)
    private var savedTypes: [SavedTripType]

    @State private var deleting: SavedTripType?

    var body: some View {
        List {
            PageTitle(text: "Trip lists")

            Text("Pick one of these when you create a trip. Edit them to match how you pack; trips you already made don't change.")
                .font(.appSubhead)
                .foregroundStyle(Theme.textSecondary)
                .pageIntroRow()

            Section {
                ForEach(presets) { preset in
                    NavigationLink(value: AccountRoute.tripList(preset)) {
                        AccountRow(symbol: preset.symbol, title: preset.name, subtitle: itemCount(preset))
                    }
                }
            } header: {
                SectionLabel("Presets")
            }
            .listRowBackground(Theme.surface)

            Section {
                ForEach(savedTypes) { type in
                    NavigationLink(value: AccountRoute.tripList(type)) {
                        AccountRow(symbol: type.symbol, title: type.name, subtitle: itemCount(type))
                    }
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) { deleting = type } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .tint(Theme.danger)
                    }
                }
            } header: {
                SectionLabel("Your trip types")
            } footer: {
                Text(savedTypes.isEmpty
                     ? "Save any trip as a trip type from its \u{2026} menu to see it here."
                     : "Swipe left on a trip type to delete it.")
                    .font(.appCaption)
                    .foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(Space.l)
        .pageBackground()
        .inlinePageTitle("Trip lists")
        .confirmationDialog("Delete this trip type?", isPresented: isDeleting, titleVisibility: .visible,
                            presenting: deleting) { type in
            Button("Delete \(type.name)", role: .destructive) {
                withAnimation { context.delete(type) }
            }
        } message: { _ in
            Text("Trips you already made from it keep their items.")
        }
    }

    private var isDeleting: Binding<Bool> {
        Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })
    }

    private func itemCount(_ list: SavedTripType) -> String {
        "\(list.items.count) item\(list.items.count == 1 ? "" : "s")"
    }
}

/// Edit the items in a preset or saved trip type.
struct TripListEditorView: View {
    @Bindable var list: SavedTripType

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \CustomCategory.createdAt) private var customCategories: [CustomCategory]

    @State private var showingAdd = false
    @State private var editing: SavedTripTypeItem?
    @State private var renaming = false
    @State private var changingIcon: CategoryOption?
    @FocusState private var notesFocused: Bool
    @State private var confirmingReset = false
    @State private var confirmingDelete = false
    @State private var lastCategory = ItemCategory.clothes.rawValue

    private var catalog: CategoryCatalog { CategoryCatalog(custom: customCategories) }

    private static let titleRowID = "list-title"

    var body: some View {
        ScrollViewReader { proxy in
            List {
                EditableTitle(name: $list.name, isEditing: $renaming,
                              placeholder: "List name", hint: "Renames the list")
                    .id(Self.titleRowID)
                    .pageTitleRow()

                notesField

                if list.items.isEmpty {
                    Text("This list is empty. Tap + below to add items.")
                        .font(.appSubhead)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Space.xl)
                        .listRowBackground(Color.clear)
                }

                ForEach(catalog.used(by: list.items)) { category in
                    Section {
                        ForEach(catalog.items(list.orderedItems, in: category.key)) { item in
                            EditableCardRow(itemName: item.name, quantity: item.quantity,
                                            onEdit: { editing = item }) {
                                ListItemLabel(name: item.name, quantity: item.quantity)
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) { delete(item) } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                .tint(Theme.danger)
                            }
                        }
                    } header: {
                        ListSectionHeader(category: category) { changingIcon = category }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(Space.l)
            .scrollDismissesKeyboard(.interactively)
            .pageBackground()
            .inlinePageTitle(list.name)
            .onChange(of: renaming) { _, isRenaming in
                // Rename from the menu can start with the title scrolled away, so bring it back.
                guard isRenaming else { return }
                withAnimation(reduceMotion ? nil : .snappy) { proxy.scrollTo(Self.titleRowID, anchor: .top) }
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) { menu }
        }
        .addItemDestination("\(list.name) list") { showingAdd = true }
        .sheet(isPresented: $showingAdd) {
            AddItemSheet(initialCategory: lastCategory) { item in
                lastCategory = item.categoryKey
                withAnimation { list.addItem(item.name, categoryKey: item.categoryKey, quantity: item.quantity) }
            }
        }
        .sheet(item: $editing) { item in
            EditItemSheet(item: item)
        }
        .categoryIconSheet($changingIcon)
        .confirmationDialog("Reset \(list.name)?", isPresented: $confirmingReset, titleVisibility: .visible) {
            Button("Reset to original items", role: .destructive) {
                withAnimation { list.resetToDefaults() }
            }
        } message: {
            Text("Your changes to this list will be replaced with the original name and items.")
        }
        .confirmationDialog("Delete this trip type?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete \(list.name)", role: .destructive) {
                dismiss()
                context.delete(list)
            }
        } message: {
            Text("Trips you already made from it keep their items.")
        }
    }

    private var menu: some View {
        Menu {
            Button { renaming = true } label: { Label("Rename", systemImage: "pencil") }
            if list.isPreset {
                Button { confirmingReset = true } label: {
                    Label("Reset to original", systemImage: "arrow.counterclockwise")
                }
            } else {
                Divider()
                Button(role: .destructive) { confirmingDelete = true } label: {
                    Label("Delete trip type", systemImage: "trash")
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 17, weight: .semibold))
        }
        .accessibilityLabel("List options")
    }

    /// An optional description under the name. Empty, it reads "Add a description"; tap to write one.
    /// It saves as you type, and Return finishes it (it's one paragraph).
    private var notesField: some View {
        TextField("", text: $list.notes,
                  prompt: Text("\(Image(systemName: "plus")) Add a description").foregroundStyle(Theme.textTertiary),
                  axis: .vertical)
            .font(.appSubhead)
            .foregroundStyle(Theme.textSecondary)
            .tint(Theme.accent)
            .lineLimit(1...6)
            .submitLabel(.done)
            .focused($notesFocused)
            .onChange(of: list.notes) { _, text in
                // In a field that grows, Return types a line break; treat it as Done instead.
                guard text.contains("\n") else { return }
                list.notes = text.replacingOccurrences(of: "\n", with: "")
                notesFocused = false
            }
            .onChange(of: notesFocused) { _, isFocused in
                if !isFocused { list.notes = list.notes.trimmingCharacters(in: .whitespacesAndNewlines) }
            }
            .accessibilityLabel("Description")
            .pageIntroRow()
    }

    private func delete(_ item: SavedTripTypeItem) {
        withAnimation {
            list.items.removeAll { $0 == item }
            context.delete(item)
        }
    }
}
