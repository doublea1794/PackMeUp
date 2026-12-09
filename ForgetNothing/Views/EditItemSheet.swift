import SwiftUI
import SwiftData

/// Edit an item's name, category and quantity. Works for trip items, essentials and trip list items.
struct EditItemSheet<Item: PackableItem>: View {
    let item: Item

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \CustomCategory.createdAt) private var customCategories: [CustomCategory]
    @State private var name: String
    @State private var categoryKey: String
    @State private var quantity: Int
    @State private var creatingCategory = false

    init(item: Item) {
        self.item = item
        _name = State(initialValue: item.name)
        _categoryKey = State(initialValue: item.categoryRaw)
        _quantity = State(initialValue: item.quantity)
    }

    private var catalog: CategoryCatalog { CategoryCatalog(custom: customCategories) }
    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Item name", text: $name)
                        .font(.appBody)
                    HStack {
                        Text("Quantity")
                        Spacer()
                        QuantityStepper(value: $quantity)
                    }
                    Picker("Category", selection: $categoryKey) {
                        ForEach(catalog.all) { option in
                            Label(option.title, systemImage: option.symbol).tag(option.key)
                        }
                    }
                    Button { creatingCategory = true } label: {
                        Label("New category", systemImage: "plus")
                            .foregroundStyle(Theme.accentText)
                    }
                }
                .listRowBackground(Theme.surface)
            }
            .pageBackground()
            .navigationTitle("Edit item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.textPrimary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        item.name = trimmed
                        item.categoryRaw = categoryKey
                        item.quantity = quantity
                        dismiss()
                    } label: {
                        Text("Save").foregroundStyle(trimmed.isEmpty ? Theme.textTertiary : Theme.onAccent)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .foregroundStyle(Theme.onAccent)
                    .disabled(trimmed.isEmpty)
                }
            }
            .sheet(isPresented: $creatingCategory) {
                CategoryEditorSheet(category: nil) { created in categoryKey = created.key }
            }
            .onAppear { categoryKey = catalog.resolvedKey(categoryKey) }
        }
        .foregroundStyle(Theme.textPrimary)
        .tint(Theme.accentText)
        .presentationBackground(Theme.background)
        .presentationDetents([.medium, .large])
    }
}
