import SwiftUI
import SwiftData

/// Create a trip from scratch, from a preset list, from a saved trip type, or by duplicating a past trip.
struct NewTripSheet: View {
    enum StartingPoint: Hashable {
        case blank
        case saved(SavedTripType)
        case copy(Trip)
    }

    let pastTrips: [Trip]
    var onCreate: (Trip) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @Query(sort: \EssentialItem.createdAt) private var essentials: [EssentialItem]
    @Query(filter: #Predicate<SavedTripType> { $0.presetKey != nil }, sort: \SavedTripType.createdAt)
    private var presets: [SavedTripType]
    @Query(filter: #Predicate<SavedTripType> { $0.presetKey == nil }, sort: \SavedTripType.createdAt)
    private var savedTypes: [SavedTripType]

    @State private var hasDate = false
    @State private var date = Calendar.current.date(byAdding: .day, value: 7, to: .now) ?? .now
    @State private var isMultiDay = false
    @State private var endDate = Calendar.current.date(byAdding: .day, value: 9, to: .now) ?? .now
    @State private var askingAboutEssentials = false
    @State private var start: StartingPoint = .blank
    @State private var destination: DestinationPlace?
    @State private var bringsBags = false
    @State private var bagPlan = BagPlan.starter
    @State private var travelMode: TravelMode?
    @FocusState private var nameFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("", text: $name, prompt: Text(defaultName).foregroundStyle(Theme.textTertiary))
                        .font(.appBody)
                        .focused($nameFocused)
                        .submitLabel(.done)
                    destinationRow
                    TripDateFields(hasDate: $hasDate, start: $date, isMultiDay: $isMultiDay, end: $endDate)
                }
                .listRowBackground(Theme.surface)

                Section {
                    TravelModePicker(selection: $travelMode)
                } header: {
                    SectionLabel("How will you get there?")
                }
                .listRowBackground(Theme.surface)

                Section {
                    BagPlanFields(bringsBags: $bringsBags, plan: $bagPlan)
                }
                .listRowBackground(Theme.surface)

                Section {
                    option(.blank, title: "Blank list", subtitle: "Add your own items", symbol: "square.dashed")
                    ForEach(presets) { preset in
                        option(.saved(preset), title: preset.name,
                               subtitle: "\(preset.items.count) items", symbol: preset.symbol)
                    }
                } header: {
                    SectionLabel("Start from")
                }
                .listRowBackground(Theme.surface)

                if !savedTypes.isEmpty {
                    Section {
                        ForEach(savedTypes) { type in
                            option(.saved(type), title: type.name,
                                   subtitle: "\(type.items.count) items", symbol: "square.stack")
                        }
                        .onDelete(perform: deleteSavedTypes)
                    } header: {
                        SectionLabel("Your trip types")
                    }
                    .listRowBackground(Theme.surface)
                }

                if !pastTrips.isEmpty {
                    Section {
                        ForEach(pastTrips) { trip in
                            option(.copy(trip), title: trip.name,
                                   subtitle: "\(trip.items.count) items", symbol: "arrow.triangle.2.circlepath")
                        }
                    } header: {
                        SectionLabel("Duplicate a past trip")
                    }
                    .listRowBackground(Theme.surface)
                }
            }
            .pageBackground()
            .onChange(of: date) { _, newStart in endDate = TripDateFields.adjustedEnd(endDate, forStart: newStart) }
            .onChange(of: start) { _, chosen in
                // Duplicating a trip brings its bags and way of getting there along, unless already set here.
                guard case .copy(let source) = chosen else { return }
                if travelMode == nil, let mode = source.travelMode {
                    withAnimation { travelMode = mode }
                }
                if source.bringsBags, !bringsBags {
                    bagPlan = source.bagPlan
                    withAnimation { bringsBags = true }
                }
            }
            .navigationTitle("New trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.textPrimary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: createTapped) { Text("Create").foregroundStyle(Theme.onAccent) }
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
        .alert("Add your essentials?", isPresented: $askingAboutEssentials) {
            Button(addEssentialsTitle) { create(addingEssentials: true) }
            Button("Not now", role: .cancel) { create(addingEssentials: false) }
        } message: {
            Text(missingEssentialsSummary)
        }
    }

    /// One destination for the new trip; more can be added from the trip's menu.
    private var destinationRow: some View {
        NavigationLink {
            DestinationSearchView { destination = $0 }
        } label: {
            HStack(spacing: Space.s) {
                Text("Destination")
                Spacer(minLength: Space.s)
                Text(destination?.name ?? "Optional")
                    .foregroundStyle(destination == nil ? Theme.textTertiary : Theme.textSecondary)
                    .lineLimit(1)
                if destination != nil {
                    Button { destination = nil } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(Theme.textTertiary)
                            .frame(width: 32, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Remove destination")
                }
            }
            .font(.appBody)
        }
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

    /// Essentials the chosen starting list doesn't already have (matched by name, like `addEssentials`).
    private var missingEssentials: [EssentialItem] {
        let names: [String] = switch start {
        case .blank: []
        case .saved(let type): type.items.map(\.name)
        case .copy(let trip): trip.items.map(\.name)
        }
        let existing = Set(names.map { $0.lowercased() })
        return essentials.filter { !existing.contains($0.name.lowercased()) }
    }

    private var addEssentialsTitle: String {
        let count = missingEssentials.count
        return count == 1 ? "Add 1 essential" : "Add \(count) essentials"
    }

    /// "Phone charger, Wallet, ID, Toothbrush, Medications, and 3 more"
    private var missingEssentialsSummary: String {
        let names = missingEssentials.map(\.name)
        var parts = Array(names.prefix(5))
        if names.count > parts.count { parts.append("\(names.count - parts.count) more") }
        return ListFormatter.localizedString(byJoining: parts)
    }

    private var defaultName: String {
        switch start {
        case .blank: destination?.name ?? "Trip name"
        case .saved(let type): type.defaultTripName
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

    /// Asks about essentials first, unless there are none the trip would get.
    private func createTapped() {
        if missingEssentials.isEmpty {
            create(addingEssentials: false)
        } else {
            nameFocused = false
            askingAboutEssentials = true
        }
    }

    private func create(addingEssentials: Bool) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let finalName = trimmed.isEmpty ? (start == .blank && destination == nil ? "New trip" : defaultName) : trimmed
        let trip = Trip(name: finalName, date: hasDate ? date : nil)
        trip.endDate = hasDate && isMultiDay ? endDate : nil
        context.insert(trip)
        if let destination { trip.addDestination(destination) }
        trip.travelMode = travelMode
        let bagPlan = bagPlan.withoutEmptyCustomBags
        if bringsBags && !bagPlan.isEmpty {
            trip.bringsBags = true
            trip.bagPlan = bagPlan
            if case .copy(let source) = start, trip.showsAirline { trip.airlineCode = source.airlineCode }
        }

        switch start {
        case .blank:
            break
        case .saved(let type):
            trip.addItems(from: type.orderedItems)
        case .copy(let source):
            trip.addItems(copyingFrom: source)
        }
        if addingEssentials {
            trip.addEssentials(essentials) // skips anything the starting list already added
        }

        dismiss()
        onCreate(trip)
    }
}
