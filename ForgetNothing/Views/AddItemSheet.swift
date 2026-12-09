import SwiftUI

/// Sheet for adding items. Stays open after each add so a list can be built quickly.
struct AddItemSheet: View {
    var title: String
    var onAdd: (String, ItemCategory) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var category: ItemCategory
    @State private var addedCount = 0
    @FocusState private var focused: Bool

    init(title: String = "Add item", initialCategory: ItemCategory, onAdd: @escaping (String, ItemCategory) -> Void) {
        self.title = title
        self.onAdd = onAdd
        _category = State(initialValue: initialCategory)
    }

    private var trimmed: String { text.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Space.l) {
                TextField("", text: $text, prompt: Text("Item name").foregroundStyle(Theme.textTertiary))
                    .font(.appBody)
                    .foregroundStyle(Theme.textPrimary)
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit(add)
                    .padding(.horizontal, Space.l)
                    .frame(minHeight: 52)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(focused ? Theme.accent.opacity(0.5) : Theme.border, lineWidth: 1)
                    }

                VStack(alignment: .leading, spacing: Space.s) {
                    Text("Category")
                        .font(.appCaption)
                        .foregroundStyle(Theme.textSecondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Space.s) {
                            ForEach(ItemCategory.allCases) { option in
                                CategoryPill(category: option, isSelected: option == category) {
                                    category = option
                                }
                            }
                        }
                    }
                    .scrollClipDisabled()
                }

                Button(action: add) {
                    HStack(spacing: Space.s) {
                        Image(systemName: "plus")
                        Text("Add to \(category.title)")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(trimmed.isEmpty)

                if addedCount > 0 {
                    Label("\(addedCount) added", systemImage: "checkmark")
                        .font(.appCaption)
                        .foregroundStyle(Theme.accentText)
                        .frame(maxWidth: .infinity)
                        .contentTransition(.numericText())
                }

                Spacer(minLength: 0)
            }
            .padding(Space.l)
            .background(Theme.background)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(Theme.textPrimary)
                }
            }
        }
        .foregroundStyle(Theme.textPrimary)
        .tint(Theme.accentText)
        .presentationBackground(Theme.background)
        .presentationDetents([.medium, .large])
        .onAppear { focused = true }
        .sensoryFeedback(.success, trigger: addedCount)
    }

    private func add() {
        guard !trimmed.isEmpty else { return }
        onAdd(trimmed, category)
        text = ""
        withAnimation(.snappy) { addedCount += 1 }
        focused = true // keep the keyboard up for the next item
    }
}

/// Selectable category option: sand when idle, evergreen when chosen.
private struct CategoryPill: View {
    let category: ItemCategory
    let isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.xs + 2) {
                Image(systemName: category.symbol)
                    .font(.system(size: 14, weight: .medium))
                Text(category.title)
                    .font(.inter(15, .medium, relativeTo: .subheadline))
            }
            .foregroundStyle(isSelected ? Theme.onAccent : Theme.textPrimary)
            .padding(.horizontal, Space.m + 2)
            .frame(minHeight: 40)
            .background(isSelected ? Theme.accent : Theme.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(isSelected ? Color.clear : Theme.border, lineWidth: 1))
            .contentShape(Capsule().inset(by: -4))
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.15), value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
