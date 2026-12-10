import SwiftUI
import SwiftData

/// Items the user always packs. Creating a trip offers to add them, and a trip's menu adds them later.
struct EssentialsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \EssentialItem.createdAt) private var essentials: [EssentialItem]
    @Query(sort: \CustomCategory.createdAt) private var customCategories: [CustomCategory]

    @State private var showingAdd = false
    @State private var editing: EssentialItem?
    @State private var changingIcon: CategoryOption?

    private var catalog: CategoryCatalog { CategoryCatalog(custom: customCategories) }

    var body: some View {
        List {
            PageTitle(text: "Essentials")

            Text("When you create a trip, you can add these in one tap. To add them to an existing trip, use Add essentials in the trip's menu.")
                .font(.appSubhead)
                .foregroundStyle(Theme.textSecondary)
                .pageIntroRow()

            if essentials.isEmpty {
                Text("No essentials yet. Tap + below to add one.")
                    .font(.appSubhead)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Space.xl)
                    .listRowBackground(Color.clear)
            }

            ForEach(catalog.used(by: essentials)) { category in
                Section {
                    ForEach(catalog.items(essentials, in: category.key)) { essential in
                        EditableCardRow(itemName: essential.name, quantity: essential.quantity,
                                        onEdit: { editing = essential }) {
                            ListItemLabel(name: essential.name, quantity: essential.quantity)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                withAnimation { context.delete(essential) }
                            } label: {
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
        .pageBackground()
        .inlinePageTitle("Essentials")
        .addItemDestination("Essentials") { showingAdd = true }
        .sheet(isPresented: $showingAdd) {
            AddItemSheet(title: "Add essential", initialCategory: ItemCategory.tech.rawValue) { item in
                let duplicate = essentials.contains { $0.name.lowercased() == item.name.lowercased() }
                guard !duplicate else { return }
                withAnimation {
                    context.insert(EssentialItem(name: item.name, categoryKey: item.categoryKey, quantity: item.quantity))
                }
            }
        }
        .sheet(item: $editing) { essential in
            EditItemSheet(item: essential)
        }
        .categoryIconSheet($changingIcon)
    }
}

/// Item name with its quantity, for the Essentials and trip list editors.
struct ListItemLabel: View {
    let name: String
    let quantity: Int

    var body: some View {
        HStack(spacing: Space.s) {
            Text(name)
                .font(.appBody)
                .foregroundStyle(Theme.textPrimary)
            QuantityBadge(quantity: quantity)
        }
    }
}

/// Category heading for the Essentials and trip list editors. Tap the icon to change it.
struct ListSectionHeader: View {
    let category: CategoryOption
    var onChangeIcon: () -> Void

    var body: some View {
        HStack(spacing: Space.m) {
            CategoryIconButton(category: category, action: onChangeIcon)
            Text(category.title)
                .font(.appSection)
                .foregroundStyle(Theme.textPrimary)
        }
        .textCase(nil)
        .frame(minHeight: 44)
        .categoryHeaderInsets()
    }
}
