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
            Text("Pick one of these when you create a trip. Edit them to match how you pack; trips you already made don't change.")
                .font(.appSubhead)
                .foregroundStyle(Theme.textSecondary)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: Space.l, bottom: Space.s, trailing: Space.l))

            Section {
                ForEach(presets) { preset in
                    NavigationLink(value: AccountRoute.tripList(preset)) {
                        AccountRow(symbol: preset.symbol, title: preset.name, subtitle: itemCount(preset))
                    }
                }
            } header: {
                sectionHeader("Presets")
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
                sectionHeader("Your trip types")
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
        .pageBackground()
        .navigationTitle("Trip lists")
        .navigationBarTitleDisplayMode(.large)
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

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.appCaption)
            .foregroundStyle(Theme.textSecondary)
            .textCase(nil)
    }
}

/// Edit the items in a preset or saved trip type.
struct TripListEditorView: View {
    @Bindable var list: SavedTripType

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \CustomCategory.createdAt) private var customCategories: [CustomCategory]

    @State private var showingAdd = false
    @State private var editing: SavedTripTypeItem?
    @State private var showingRename = false
    @State private var renameText = ""
    @State private var confirmingReset = false
    @State private var confirmingDelete = false
    @State private var lastCategory = ItemCategory.clothes.rawValue

    private var catalog: CategoryCatalog { CategoryCatalog(custom: customCategories) }

    var body: some View {
        List {
            Text(list.isPreset
                 ? "Used when you start a trip from \(list.name). Trips you already made don't change."
                 : "Used when you start a trip from this trip type. Trips you already made don't change.")
                .font(.appSubhead)
                .foregroundStyle(Theme.textSecondary)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: Space.l, bottom: Space.s, trailing: Space.l))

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
                    let items = catalog.items(list.orderedItems, in: category.key)
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        EditableCardRow(itemName: item.name, isFirst: index == 0,
                                        isLast: index == items.count - 1,
                                        onEdit: { editing = item }) {
                            Button { editing = item } label: {
                                ListItemLabel(name: item.name, quantity: item.quantity)
                            }
                            .buttonStyle(.plain)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { delete(item) } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            .tint(Theme.danger)
                        }
                        .accessibilityHint("Edits this item")
                    }
                } header: {
                    ListSectionHeader(category: category)
                }
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(Space.l)
        .pageBackground()
        .navigationTitle(list.name)
        .navigationBarTitleDisplayMode(.large)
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
        .alert("Rename list", isPresented: $showingRename) {
            TextField("Name", text: $renameText)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                let name = renameText.trimmingCharacters(in: .whitespaces)
                if !name.isEmpty { list.name = name }
            }
        }
        .confirmationDialog("Reset \(list.name)?", isPresented: $confirmingReset, titleVisibility: .visible) {
            Button("Reset to original items", role: .destructive) {
                withAnimation { list.resetToDefaults() }
            }
        } message: {
            Text("Your changes to this list will be replaced with the original items.")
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
            Button {
                renameText = list.name
                showingRename = true
            } label: { Label("Rename", systemImage: "pencil") }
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

    private func delete(_ item: SavedTripTypeItem) {
        withAnimation {
            list.items.removeAll { $0 == item }
            context.delete(item)
        }
    }
}
