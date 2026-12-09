import SwiftUI
import SwiftData

/// Create a trip from scratch, from a preset template, from a saved trip type, or by duplicating a past trip.
struct NewTripSheet: View {
    enum StartingPoint: Hashable {
        case blank
        case template(TripTemplate)
        case saved(SavedTripType)
        case copy(Trip)
    }

    let pastTrips: [Trip]
    var onCreate: (Trip) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @Query(sort: \EssentialItem.createdAt) private var essentials: [EssentialItem]
    @Query(sort: \SavedTripType.createdAt) private var savedTypes: [SavedTripType]

    @State private var hasDate = false
    @State private var date = Calendar.current.date(byAdding: .day, value: 7, to: .now) ?? .now
    @State private var isMultiDay = false
    @State private var endDate = Calendar.current.date(byAdding: .day, value: 9, to: .now) ?? .now
    @State private var includeEssentials = true
    @State private var start: StartingPoint = .blank
    @FocusState private var nameFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("", text: $name, prompt: Text(defaultName).foregroundStyle(Theme.textTertiary))
                        .font(.appBody)
                        .focused($nameFocused)
                        .submitLabel(.done)
                    TripDateFields(hasDate: $hasDate, start: $date, isMultiDay: $isMultiDay, end: $endDate)
                }
                .listRowBackground(Theme.surface)

                if !essentials.isEmpty {
                    Section {
                        Toggle(isOn: $includeEssentials) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Include essentials").font(.appBody)
                                Text(essentialsSummary)
                                    .font(.appCaption)
                                    .foregroundStyle(Theme.textSecondary)
                                    .lineLimit(1)
                            }
                        }
                        .tint(Theme.accent)
                    }
                    .listRowBackground(Theme.surface)
                }

                Section {
                    option(.blank, title: "Blank list", subtitle: "Add your own items", symbol: "square.dashed")
                    ForEach(TripTemplate.allCases) { template in
                        option(.template(template), title: template.title,
                               subtitle: "\(template.items.count) items", symbol: template.symbol)
                    }
                } header: {
                    sectionHeader("Start from")
                }
                .listRowBackground(Theme.surface)

                Section {
                    ForEach(savedTypes) { type in
                        option(.saved(type), title: type.name,
                               subtitle: "\(type.items.count) items", symbol: "square.stack")
                    }
                    .onDelete(perform: deleteSavedTypes)
                } header: {
                    sectionHeader("Your trip types")
                } footer: {
                    Text(savedTypes.isEmpty
                         ? "Save any trip as a trip type from its \u{2026} menu to reuse its list here."
                         : "Swipe left on a trip type to delete it.")
                        .font(.appCaption)
                        .foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)

                if !pastTrips.isEmpty {
                    Section {
                        ForEach(pastTrips) { trip in
                            option(.copy(trip), title: trip.name,
                                   subtitle: "\(trip.items.count) items", symbol: "arrow.triangle.2.circlepath")
                        }
                    } header: {
                        sectionHeader("Duplicate a past trip")
                    }
                    .listRowBackground(Theme.surface)
                }
            }
            .pageBackground()
            .onChange(of: date) { _, newStart in endDate = TripDateFields.adjustedEnd(endDate, forStart: newStart) }
            .navigationTitle("New trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.textPrimary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: create) { Text("Create").foregroundStyle(Theme.onAccent) }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                        .foregroundStyle(Theme.onAccent)
                }
            }
        }
        .foregroundStyle(Theme.textPrimary)
        .tint(Theme.accentText)
        .presentationBackground(Theme.background)
        .onAppear { nameFocused = true }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.appCaption)
            .foregroundStyle(Theme.textSecondary)
            .textCase(nil)
    }

    private func option(_ value: StartingPoint, title: String, subtitle: String, symbol: String) -> some View {
        Button {
            start = value
        } label: {
            HStack(spacing: Space.m) {
                CategoryChip(symbol: symbol, size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.appBody).foregroundStyle(Theme.textPrimary)
                    Text(subtitle).font(.appCaption).foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                if start == value {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(Theme.accent)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.15), value: start == value)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(start == value ? .isSelected : [])
    }

    /// "6 items: Phone charger, Wallet, ID..."
    private var essentialsSummary: String {
        let names = essentials.prefix(3).map(\.name).joined(separator: ", ")
        let more = essentials.count > 3 ? "…" : ""
        return "\(essentials.count) items: \(names)\(more)"
    }

    private var defaultName: String {
        switch start {
        case .blank: "Trip name"
        case .template(let template): "\(template.title) trip"
        case .saved(let type): type.name
        case .copy(let trip): trip.name
        }
    }

    private func deleteSavedTypes(at offsets: IndexSet) {
        for index in offsets {
            let type = savedTypes[index]
            if start == .saved(type) { start = .blank }
            context.delete(type)
        }
    }

    private func create() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let finalName = trimmed.isEmpty ? (start == .blank ? "New trip" : defaultName) : trimmed
        let trip = Trip(name: finalName, date: hasDate ? date : nil)
        trip.endDate = hasDate && isMultiDay ? endDate : nil
        context.insert(trip)

        switch start {
        case .blank:
            break
        case .template(let template):
            for (itemName, category) in template.items { trip.addItem(itemName, category: category) }
        case .saved(let type):
            for item in type.orderedItems { trip.addItem(item.name, category: item.category) }
        case .copy(let source):
            for item in source.items.sorted(by: { $0.createdAt < $1.createdAt }) {
                trip.addItem(item.name, category: item.category)
            }
        }
        if includeEssentials {
            trip.addEssentials(essentials) // skips anything the template already added
        }

        dismiss()
        onCreate(trip)
    }
}
