import SwiftUI

struct EditItemSheet: View {
    let item: PackingItem

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var category: ItemCategory

    init(item: PackingItem) {
        self.item = item
        _name = State(initialValue: item.name)
        _category = State(initialValue: item.category)
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Item name", text: $name)
                        .font(.appBody)
                    Picker("Category", selection: $category) {
                        ForEach(ItemCategory.allCases) { category in
                            Label(category.title, systemImage: category.symbol).tag(category)
                        }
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
                        item.category = category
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
        }
        .foregroundStyle(Theme.textPrimary)
        .tint(Theme.accentText)
        .presentationBackground(Theme.background)
        .presentationDetents([.medium])
    }
}
