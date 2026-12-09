import SwiftUI
import SwiftData

/// Built-in categories for reference, plus the user's own, which they can add, rename and delete.
struct CategoriesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \CustomCategory.createdAt) private var customCategories: [CustomCategory]

    @State private var creating = false
    @State private var editing: CustomCategory?
    @State private var deleting: CustomCategory?

    var body: some View {
        List {
            Section {
                ForEach(customCategories) { category in
                    Button { editing = category } label: {
                        row(title: category.name, symbol: category.symbol, showsChevron: true)
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) { deleting = category } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .tint(Theme.danger)
                    }
                    .accessibilityHint("Edits this category")
                }
                Button { creating = true } label: {
                    Label("New category", systemImage: "plus")
                        .font(.appBody)
                        .foregroundStyle(Theme.accentText)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
            } header: {
                sectionHeader("Your categories")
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
                    row(title: category.title, symbol: category.symbol, showsChevron: false)
                }
            } header: {
                sectionHeader("Built in")
            }
            .listRowBackground(Theme.surface)
        }
        .listStyle(.insetGrouped)
        .pageBackground()
        .navigationTitle("Categories")
        .navigationBarTitleDisplayMode(.large)
        .addButtonAction("New category") { creating = true }
        .sheet(isPresented: $creating) {
            CategoryEditorSheet(category: nil)
        }
        .sheet(item: $editing) { category in
            CategoryEditorSheet(category: category)
        }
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

    private func row(title: String, symbol: String, showsChevron: Bool) -> some View {
        HStack(spacing: Space.m) {
            CategoryChip(symbol: symbol, size: 30)
            Text(title)
                .font(.appBody)
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.appCaption)
            .foregroundStyle(Theme.textSecondary)
            .textCase(nil)
    }
}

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
        _symbol = State(initialValue: category?.symbol ?? CustomCategory.symbols[0])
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
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.s), count: 6),
                              spacing: Space.s) {
                        ForEach(CustomCategory.symbols, id: \.self) { option in
                            Button { symbol = option } label: {
                                Image(systemName: option)
                                    .font(.system(size: 18, weight: .medium))
                                    .foregroundStyle(option == symbol ? Theme.onAccent : Theme.earth)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(option == symbol ? Theme.accent : Theme.earthSoft,
                                                in: RoundedRectangle(cornerRadius: Radius.chip + 2, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(option.replacingOccurrences(of: ".", with: " "))
                            .accessibilityAddTraits(option == symbol ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, Space.xs)
                    .animation(.easeOut(duration: 0.15), value: symbol)
                } header: {
                    Text("Icon")
                        .font(.appCaption)
                        .foregroundStyle(Theme.textSecondary)
                        .textCase(nil)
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
