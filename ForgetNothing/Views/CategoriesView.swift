import SwiftUI
import SwiftData

/// Built-in categories and the user's own. Tap any category's icon to change it; the user's own
/// can also be renamed and deleted.
struct CategoriesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \CustomCategory.createdAt) private var customCategories: [CustomCategory]

    @State private var creating = false
    @State private var editing: CustomCategory?
    @State private var deleting: CustomCategory?
    @State private var changingIcon: CategoryOption?

    var body: some View {
        List {
            PageTitle(text: "Categories")

            Section {
                ForEach(customCategories) { category in
                    row(category.option) { editing = category }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { deleting = category } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            .tint(Theme.danger)
                        }
                        .accessibilityHint("Edits this category")
                }
                Button { creating = true } label: {
                    HStack(spacing: Space.m) {
                        // Sized like the category icons, so the label starts where their names do.
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.accentText)
                            .frame(width: CategoryRowMetrics.chipSize, height: CategoryRowMetrics.chipSize)
                            .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: Radius.chip, style: .continuous))
                            .accessibilityHidden(true)
                        Text("New category")
                            .font(.appBody)
                            .foregroundStyle(Theme.accentText)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: CategoryRowMetrics.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } header: {
                SectionLabel("Your categories")
            } footer: {
                Text(customCategories.isEmpty
                     ? "Make your own groups, like Kids, Ski gear or Camera."
                     : "Swipe left to delete. Items in a deleted category move to Other.")
                    .font(.appCaption)
                    .foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)

            Section {
                ForEach(ItemCategory.allCases) { category in
                    row(category.option) { changingIcon = category.option }
                        .accessibilityHint("Changes this category's icon")
                }
            } header: {
                SectionLabel("Built in")
            } footer: {
                Text("Tap a category's icon to change it.")
                    .font(.appCaption)
                    .foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(Space.l)
        .pageBackground()
        .inlinePageTitle("Categories")
        .sheet(isPresented: $creating) {
            CategoryEditorSheet(category: nil)
        }
        .sheet(item: $editing) { category in
            CategoryEditorSheet(category: category)
        }
        .categoryIconSheet($changingIcon)
        .confirmationDialog("Delete this category?", isPresented: isDeleting, titleVisibility: .visible,
                            presenting: deleting) { category in
            Button("Delete \(category.name)", role: .destructive) {
                withAnimation { CustomCategory.delete(category, in: context) }
            }
        } message: { _ in
            Text("Items in it move to Other.")
        }
    }

    private var isDeleting: Binding<Bool> {
        Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })
    }

    /// The icon opens the icon picker; the rest of the row runs `action`.
    private func row(_ category: CategoryOption, action: @escaping () -> Void) -> some View {
        HStack(spacing: Space.m) {
            CategoryIconButton(category: category, size: CategoryRowMetrics.chipSize) {
                changingIcon = category
            }
            Button(action: action) {
                HStack(spacing: Space.m) {
                    Text(category.title)
                        .font(.appBody)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.textTertiary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: CategoryRowMetrics.rowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

private enum CategoryRowMetrics {
    /// Matches the icons in Account's rows, so names start on the same line on both screens.
    static let chipSize: CGFloat = 32
    static let rowHeight: CGFloat = 48
}

// MARK: - Changing a category's icon

/// A category's icon that opens the icon picker when tapped.
struct CategoryIconButton: View {
    let category: CategoryOption
    var size: CGFloat = 30
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            CategoryChip(symbol: category.symbol, size: size)
                // Reaches past the icon so the tap target is at least 44pt without moving anything.
                .contentShape(Rectangle().inset(by: -max(0, (44 - size) / 2)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(category.title) icon")
        .accessibilityHint("Changes the icon")
    }
}

extension View {
    /// Shows the icon picker for whichever category `category` is set to.
    func categoryIconSheet(_ category: Binding<CategoryOption?>) -> some View {
        sheet(item: category) { CategoryIconSheet(category: $0) }
    }
}

/// Pick a new icon for a category, built-in or custom.
struct CategoryIconSheet: View {
    let category: CategoryOption

    @Environment(\.dismiss) private var dismiss
    @Query private var customCategories: [CustomCategory]
    @State private var symbol: String

    init(category: CategoryOption) {
        self.category = category
        _symbol = State(initialValue: category.symbol)
    }

    private var hasChanged: Bool { symbol != category.symbol }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    CategoryIconGrid(selection: $symbol)
                } header: {
                    // A preview of the category with the icon picked so far.
                    HStack(spacing: Space.m) {
                        CategoryChip(symbol: symbol, size: 32)
                        Text(category.title)
                            .font(.appHeadline)
                            .foregroundStyle(Theme.textPrimary)
                    }
                    .textCase(nil)
                    .padding(.bottom, Space.xs)
                    .animation(.easeOut(duration: 0.15), value: symbol)
                }
                .listRowBackground(Theme.surface)
            }
            .pageBackground()
            .navigationTitle("Choose icon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.textPrimary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) {
                        Text("Save").foregroundStyle(hasChanged ? Theme.onAccent : Theme.textTertiary)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .disabled(!hasChanged)
                }
            }
        }
        .foregroundStyle(Theme.textPrimary)
        .tint(Theme.accentText)
        .presentationBackground(Theme.background)
        .presentationDetents([.medium, .large])
    }

    private func save() {
        CategoryCatalog(custom: customCategories).setSymbol(symbol, forKey: category.key)
        dismiss()
    }
}

/// Icons to choose from, six to a row. An icon picked before that isn't offered anymore stays
/// first in the grid, so the current choice always shows.
struct CategoryIconGrid: View {
    @Binding var selection: String
    @State private var options: [String]

    init(selection: Binding<String>) {
        _selection = selection
        let choices = CategoryCatalog.iconChoices
        let current = selection.wrappedValue
        _options = State(initialValue: choices.contains(current) ? choices : [current] + choices)
    }

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.s), count: 6),
                  spacing: Space.s) {
            ForEach(options, id: \.self) { option in
                Button { selection = option } label: {
                    Image(systemName: option)
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(option == selection ? Theme.onAccent : Theme.earth)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(option == selection ? Theme.accent : Theme.earthSoft,
                                    in: RoundedRectangle(cornerRadius: Radius.chip + 2, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option.replacingOccurrences(of: ".", with: " "))
                .accessibilityAddTraits(option == selection ? .isSelected : [])
            }
        }
        .padding(.vertical, Space.xs)
        .animation(.easeOut(duration: 0.15), value: selection)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: - Create or edit a custom category

/// Create a category (pass nil) or rename one and change its icon.
struct CategoryEditorSheet: View {
    let category: CustomCategory?
    var onSave: (CustomCategory) -> Void = { _ in }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var customCategories: [CustomCategory]
    @State private var name: String
    @State private var symbol: String
    @FocusState private var nameFocused: Bool

    init(category: CustomCategory?, onSave: @escaping (CustomCategory) -> Void = { _ in }) {
        self.category = category
        self.onSave = onSave
        _name = State(initialValue: category?.name ?? "")
        _symbol = State(initialValue: category?.symbol ?? CustomCategory.defaultSymbol)
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }
    private var isTaken: Bool {
        CategoryCatalog(custom: customCategories).isNameTaken(trimmed, excluding: category)
    }
    private var canSave: Bool { !trimmed.isEmpty && !isTaken }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("", text: $name, prompt: Text("Category name").foregroundStyle(Theme.textTertiary))
                        .font(.appBody)
                        .focused($nameFocused)
                        .submitLabel(.done)
                        .onSubmit { if canSave { save() } }
                } footer: {
                    if isTaken {
                        Text("You already have a category with that name.")
                            .font(.appCaption)
                            .foregroundStyle(Theme.dangerText)
                    }
                }
                .listRowBackground(Theme.surface)

                Section {
                    CategoryIconGrid(selection: $symbol)
                } header: {
                    SectionLabel("Icon")
                }
                .listRowBackground(Theme.surface)
            }
            .pageBackground()
            .navigationTitle(category == nil ? "New category" : "Edit category")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.textPrimary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) {
                        Text("Save").foregroundStyle(canSave ? Theme.onAccent : Theme.textTertiary)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .disabled(!canSave)
                }
            }
        }
        .foregroundStyle(Theme.textPrimary)
        .tint(Theme.accentText)
        .presentationBackground(Theme.background)
        .presentationDetents([.large])
        .onAppear { if category == nil { nameFocused = true } }
    }

    private func save() {
        guard canSave else { return }
        if let category {
            category.name = trimmed
            category.symbol = symbol
            onSave(category)
        } else {
            let created = CustomCategory(name: trimmed, symbol: symbol)
            context.insert(created)
            onSave(created)
        }
        dismiss()
    }
}
