import SwiftUI
import SwiftData

/// Items the user always packs. Creating a trip offers to add them, and a trip's menu adds them later.
struct EssentialsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \EssentialItem.createdAt) private var essentials: [EssentialItem]
    @Query(sort: \CustomCategory.createdAt) private var customCategories: [CustomCategory]

    @State private var showingAdd = false
    @State private var editing: EssentialItem?

    private var catalog: CategoryCatalog { CategoryCatalog(custom: customCategories) }

    var body: some View {
        List {
            Text("When you create a trip, you can add these in one tap. To add them to an existing trip, use Add essentials in the trip's menu.")
                .font(.appSubhead)
                .foregroundStyle(Theme.textSecondary)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: Space.l, bottom: Space.s, trailing: Space.l))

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
                    let items = catalog.items(essentials, in: category.key)
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, essential in
                        EditableCardRow(itemName: essential.name, isFirst: index == 0,
                                        isLast: index == items.count - 1,
                                        onEdit: { editing = essential }) {
                            Button { editing = essential } label: {
                                ListItemLabel(name: essential.name, quantity: essential.quantity)
                            }
                            .buttonStyle(.plain)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                withAnimation { context.delete(essential) }
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            .tint(Theme.danger)
                        }
                        .accessibilityHint("Edits this essential")
                    }
                } header: {
                    ListSectionHeader(category: category)
                }
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(Space.l)
        .pageBackground()
        .navigationTitle("Essentials")
        .navigationBarTitleDisplayMode(.large)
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
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), quantity \(quantity)")
    }
}

/// Category heading for the Essentials and trip list editors.
struct ListSectionHeader: View {
    let category: CategoryOption

    var body: some View {
        HStack(spacing: Space.m) {
            CategoryChip(symbol: category.symbol, size: 30)
            Text(category.title)
                .font(.appSection)
                .foregroundStyle(Theme.textPrimary)
        }
        .textCase(nil)
        .frame(minHeight: 44)
    }
}
