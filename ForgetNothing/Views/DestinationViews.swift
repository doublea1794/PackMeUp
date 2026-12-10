import SwiftUI
import MapKit

/// Search for a place and pick it. Pushed inside a sheet's NavigationStack; goes back after a pick.
struct DestinationSearchView: View {
    var onPick: (DestinationPlace) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var search = DestinationSearch()
    @State private var query = ""
    @State private var resolving: MKLocalSearchCompletion?
    @State private var errorMessage: String?
    @FocusState private var focused: Bool

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        Form {
            Section {
                HStack(spacing: Space.s) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(Theme.textSecondary)
                        .accessibilityHidden(true)
                    TextField("", text: $query, prompt: Text("City, region or place").foregroundStyle(Theme.textTertiary))
                        .font(.appBody)
                        .focused($focused)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.words)
                        // Return only closes the keyboard: results can still be from an earlier
                        // fragment of the text, so picking the first one could choose the wrong place.
                        .submitLabel(.done)
                        .accessibilityLabel("Search for a destination")
                }
            }
            .listRowBackground(Theme.surface)

            if !trimmed.isEmpty {
                Section {
                    ForEach(search.results, id: \.self) { completion in
                        resultRow(completion)
                    }
                    typedNameRow
                } footer: {
                    if let errorMessage {
                        Text(errorMessage)
                            .font(.appCaption)
                            .foregroundStyle(Theme.dangerText)
                    }
                }
                .listRowBackground(Theme.surface)
            }
        }
        .pageBackground()
        .navigationTitle("Destination")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: query) { _, text in
            errorMessage = nil
            search.search(for: text)
        }
        .task { focused = true }
    }

    private func resultRow(_ completion: MKLocalSearchCompletion) -> some View {
        Button { pick(completion) } label: {
            PlaceRowLabel(symbol: "mappin.and.ellipse", title: completion.title, subtitle: completion.subtitle) {
                if resolving == completion { ProgressView() }
            }
        }
        .buttonStyle(.plain)
        .disabled(resolving != nil)
    }

    /// Keeps what was typed when search can't find it (or there's no connection).
    private var typedNameRow: some View {
        Button { finish(DestinationPlace(name: trimmed)) } label: {
            PlaceRowLabel(symbol: "character.cursor.ibeam", title: "Use \u{201C}\(trimmed)\u{201D}",
                          subtitle: "Name only, not on the map") { EmptyView() }
        }
        .buttonStyle(.plain)
        .disabled(resolving != nil)
    }

    private func pick(_ completion: MKLocalSearchCompletion) {
        guard resolving == nil else { return }
        resolving = completion
        Task {
            defer { resolving = nil }
            do {
                finish(try await search.place(for: completion))
            } catch {
                errorMessage = "Couldn't look up \(completion.title). Check your connection, or use the name only."
            }
        }
    }

    private func finish(_ place: DestinationPlace) {
        onPick(place)
        dismiss()
    }
}

/// Add, reorder and remove a trip's destinations. Changes save as they're made.
struct TripDestinationsSheet: View {
    @Bindable var trip: Trip

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var path: [Route]

    enum Route: Hashable { case search }

    init(trip: Trip) {
        self.trip = trip
        // With nothing to edit yet, open straight on search.
        _path = State(initialValue: trip.destinations.isEmpty ? [.search] : [])
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    ForEach(trip.orderedDestinations) { destination in
                        PlaceRowLabel(symbol: destination.hasCoordinates ? "mappin.and.ellipse" : "character.cursor.ibeam",
                                      title: destination.name, subtitle: detail(for: destination)) { EmptyView() }
                    }
                    .onDelete(perform: remove)
                    .onMove { trip.moveDestinations(from: $0, to: $1) }

                    NavigationLink(value: Route.search) {
                        Label("Add a destination", systemImage: "plus")
                            .font(.appBody)
                            .foregroundStyle(Theme.accentText)
                            .frame(minHeight: 44)
                    }
                } footer: {
                    Text(footer)
                        .font(.appCaption)
                        .foregroundStyle(Theme.textSecondary)
                }
                .listRowBackground(Theme.surface)
            }
            .pageBackground()
            .navigationTitle("Destinations")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Route.self) { _ in
                DestinationSearchView { place in
                    withAnimation(reduceMotion ? nil : .snappy) { trip.addDestination(place) }
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: { dismiss() }) { Text("Done").foregroundStyle(Theme.onAccent) }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                }
            }
        }
        .foregroundStyle(Theme.textPrimary)
        .tint(Theme.accentText)
        .presentationBackground(Theme.background)
    }

    private var footer: String {
        switch trip.destinations.count {
        case 0: "Add the places this trip goes to."
        case 1: "Swipe left on a destination to remove it."
        default: "Touch and hold a destination to reorder it. Swipe left to remove it."
        }
    }

    private func detail(for destination: TripDestination) -> String {
        if !destination.hasCoordinates { return "Name only, not on the map" }
        return destination.subtitle
    }

    private func remove(at offsets: IndexSet) {
        let ordered = trip.orderedDestinations
        withAnimation(reduceMotion ? nil : .snappy) {
            for index in offsets { trip.removeDestination(ordered[index]) }
        }
    }
}

/// A place in a list: icon chip, name, and a second line when there is one.
struct PlaceRowLabel<Accessory: View>: View {
    let symbol: String
    let title: String
    let subtitle: String
    @ViewBuilder var accessory: () -> Accessory

    var body: some View {
        HStack(spacing: Space.m) {
            CategoryChip(symbol: symbol, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.appBody)
                    .foregroundStyle(Theme.textPrimary)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.appCaption)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            Spacer(minLength: 0)
            accessory()
        }
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }
}
