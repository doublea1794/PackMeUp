import SwiftUI
import SwiftData

/// Items the user always packs. They're added to every new trip (and on demand to existing ones).
struct EssentialsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \EssentialItem.createdAt) private var essentials: [EssentialItem]

    @State private var showingAdd = false
    @State private var editing: EssentialItem?
    @State private var editText = ""

    private var usedCategories: [ItemCategory] {
        ItemCategory.allCases.filter { category in essentials.contains { $0.category == category } }
    }

    var body: some View {
        List {
            Text("These are added to every new trip. To add them to an existing trip, use Add essentials in the trip's menu.")
                .font(.appSubhead)
                .foregroundStyle(Theme.textSecondary)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: Space.l, bottom: Space.s, trailing: Space.l))

            if essentials.isEmpty {
                Text("No essentials yet. Tap Add essential to start.")
                    .font(.appSubhead)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Space.xl)
                    .listRowBackground(Color.clear)
            }

            ForEach(usedCategories) { category in
                Section {
                    ForEach(essentials.filter { $0.category == category }) { essential in
                        Button { startEditing(essential) } label: {
                            Text(essential.name)
                                .font(.appBody)
                                .foregroundStyle(Theme.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Theme.surface)
                        .listRowSeparatorTint(Theme.border)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                withAnimation { context.delete(essential) }
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            .tint(Theme.danger)
                        }
                        .accessibilityHint("Renames this essential")
                    }
                } header: {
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
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(Space.l)
        .pageBackground()
        .navigationTitle("Essentials")
        .navigationBarTitleDisplayMode(.large)
        .safeAreaInset(edge: .bottom) {
            Button { showingAdd = true } label: {
                HStack(spacing: Space.s) {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .semibold))
                    Text("Add essential")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .shadow(color: .black.opacity(0.12), radius: 12, x: 0, y: 6)
            .padding(.bottom, Space.s)
        }
        .sheet(isPresented: $showingAdd) {
            AddItemSheet(title: "Add essential", initialCategory: .tech) { name, category in
                let duplicate = essentials.contains { $0.name.lowercased() == name.lowercased() }
                guard !duplicate else { return }
                withAnimation { context.insert(EssentialItem(name: name, category: category)) }
            }
        }
        .alert("Rename essential", isPresented: isEditing) {
            TextField("Name", text: $editText)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                let name = editText.trimmingCharacters(in: .whitespaces)
                if let essential = editing, !name.isEmpty { essential.name = name }
            }
        }
    }

    private var isEditing: Binding<Bool> {
        Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })
    }

    private func startEditing(_ essential: EssentialItem) {
        editText = essential.name
        editing = essential
    }
}

/// Entry card at the top of the Trips list.
struct EssentialsCard: View {
    let count: Int

    var body: some View {
        HStack(spacing: Space.m) {
            Image(systemName: "star.fill")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.earth)
                .frame(width: 40, height: 40)
                .background(Theme.earthSoft, in: RoundedRectangle(cornerRadius: Radius.chip + 2, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Essentials")
                    .font(.appHeadline)
                    .foregroundStyle(Theme.textPrimary)
                Text(count == 0 ? "Items you always pack" : "\(count) item\(count == 1 ? "" : "s") added to every trip")
                    .font(.appCaption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textTertiary)
        }
        .card(padding: Space.l)
        .contentShape(RoundedRectangle(cornerRadius: Radius.card))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
