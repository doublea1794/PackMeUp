import SwiftUI
import SwiftData

/// Sheet for adding items. Stays open after each add so a list can be built quickly.
struct AddItemSheet: View {
    var title: String = "Add item"
    var initialCategory: String
    var onAdd: (NewItem) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            AddItemForm(title: title, initialCategory: initialCategory, onDone: { dismiss() }, onAdd: onAdd)
        }
        .addItemPresentation()
    }
}

extension View {
    /// Shared look for sheets that host `AddItemForm`.
    func addItemPresentation() -> some View {
        foregroundStyle(Theme.textPrimary)
            .tint(Theme.accentText)
            .presentationBackground(Theme.background)
            .presentationDetents([.medium, .large])
    }
}

/// The add-item fields without a navigation stack, so it can be pushed inside another sheet.
struct AddItemForm: View {
    var title: String
    var onDone: () -> Void
    var onAdd: (NewItem) -> Void

    @Query(sort: \CustomCategory.createdAt) private var customCategories: [CustomCategory]
    @State private var text = ""
    @State private var categoryKey: String
    @State private var quantity = 1
    @State private var addedCount = 0
    @State private var creatingCategory = false
    @FocusState private var focused: Bool

    init(title: String, initialCategory: String, onDone: @escaping () -> Void, onAdd: @escaping (NewItem) -> Void) {
        self.title = title
        self.onDone = onDone
        self.onAdd = onAdd
        _categoryKey = State(initialValue: initialCategory)
    }

    private var catalog: CategoryCatalog { CategoryCatalog(custom: customCategories) }
    private var trimmed: String { text.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        ScrollView {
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

                HStack {
                    Text("Quantity")
                        .font(.appBody)
                    Spacer()
                    QuantityStepper(value: $quantity)
                }
                .padding(.leading, Space.l)
                .padding(.trailing, Space.s)
                .frame(minHeight: 52)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Theme.border, lineWidth: 1)
                }

                VStack(alignment: .leading, spacing: Space.s) {
                    Text("Category")
                        .font(.appCaption)
                        .foregroundStyle(Theme.textSecondary)
                    ScrollViewReader { proxy in
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: Space.s) {
                                ForEach(catalog.all) { option in
                                    CategoryPill(title: option.title, symbol: option.symbol,
                                                 isSelected: option.key == categoryKey) {
                                        categoryKey = option.key
                                    }
                                    .id(option.key)
                                }
                                CategoryPill(title: "New", symbol: "plus", isSelected: false) {
                                    creatingCategory = true
                                }
                                .accessibilityLabel("New category")
                            }
                        }
                        .scrollClipDisabled()
                        .onAppear { proxy.scrollTo(categoryKey, anchor: .center) }
                        .onChange(of: categoryKey) { _, key in
                            withAnimation(.snappy) { proxy.scrollTo(key, anchor: .center) }
                        }
                    }
                }

                Button(action: add) {
                    HStack(spacing: Space.s) {
                        Image(systemName: "plus")
                        Text("Add to \(catalog.option(for: categoryKey).title)")
                            .lineLimit(1)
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
            }
            .padding(Space.l)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Theme.background)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done", action: onDone)
                    .foregroundStyle(Theme.textPrimary)
            }
        }
        .sheet(isPresented: $creatingCategory) {
            CategoryEditorSheet(category: nil) { created in
                categoryKey = created.key
            }
        }
        .onAppear { focused = true }
        .sensoryFeedback(.success, trigger: addedCount)
    }

    private func add() {
        guard !trimmed.isEmpty else { return }
        onAdd(NewItem(name: trimmed, categoryKey: categoryKey, quantity: quantity))
        text = ""
        quantity = 1
        withAnimation(.snappy) { addedCount += 1 }
        focused = true // keep the keyboard up for the next item
    }
}

/// Selectable category option: sand when idle, evergreen when chosen.
struct CategoryPill: View {
    let title: String
    let symbol: String
    let isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.xs + 2) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .medium))
                Text(title)
                    .font(.inter(15, .medium, relativeTo: .subheadline))
                    .lineLimit(1)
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

/// Compact minus / count / plus control for item quantities (1–99).
struct QuantityStepper: View {
    @Binding var value: Int
    var range: ClosedRange<Int> = 1...99

    var body: some View {
        HStack(spacing: Space.xs) {
            stepButton("minus", enabled: value > range.lowerBound) { value -= 1 }
            Text("\(value)")
                .font(.inter(17, .semibold, relativeTo: .body))
                .monospacedDigit()
                .frame(minWidth: 28)
                .contentTransition(.numericText(value: Double(value)))
            stepButton("plus", enabled: value < range.upperBound) { value += 1 }
        }
        .animation(.snappy(duration: 0.2), value: value)
        .sensoryFeedback(.selection, trigger: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Quantity")
        .accessibilityValue("\(value)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if value < range.upperBound { value += 1 }
            case .decrement: if value > range.lowerBound { value -= 1 }
            @unknown default: break
            }
        }
    }

    private func stepButton(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(enabled ? Theme.accentText : Theme.textTertiary)
                .frame(width: 36, height: 36)
                .background(enabled ? Theme.accentSoft : Theme.surfaceMuted, in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// "×3" next to an item's name. Shown only when there's more than one.
struct QuantityBadge: View {
    let quantity: Int

    var body: some View {
        if quantity > 1 {
            Text("×\(quantity)")
                .font(.inter(13, .semibold, relativeTo: .footnote))
                .monospacedDigit()
                .foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, Space.s)
                .padding(.vertical, 2)
                .background(Theme.surfaceMuted, in: Capsule())
        }
    }
}
