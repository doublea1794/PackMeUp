import SwiftUI
import SwiftData

struct TripListView: View {
    @Binding var path: [Trip]
    var onNewTrip: () -> Void
    var onOpenEssentials: () -> Void

    @Environment(\.modelContext) private var context
    @Query(sort: \Trip.createdAt, order: .reverse) private var trips: [Trip]

    @State private var renamingTrip: Trip?
    @State private var renameText = ""
    @State private var deletingTrip: Trip?

    var body: some View {
        tripList
            .overlay {
                if trips.isEmpty { emptyState }
            }
            .background(Theme.background)
            .navigationDestination(for: Trip.self) { trip in
            TripDetailView(trip: trip)
        }
        .alert("Rename trip", isPresented: isRenaming) {
            TextField("Trip name", text: $renameText)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                let name = renameText.trimmingCharacters(in: .whitespaces)
                if let trip = renamingTrip, !name.isEmpty { trip.name = name }
            }
        }
        .confirmationDialog("Delete this trip?", isPresented: isDeleting, titleVisibility: .visible,
                            presenting: deletingTrip) { trip in
            Button("Delete \(trip.name)", role: .destructive) { delete(trip) }
        } message: { _ in
            Text("Its checklist and reminder will be removed.")
        }
    }

    private var tripList: some View {
        List {
            // A plain list has no side margin of its own, so the title adds the cards' margin to
            // start where their contents do.
            PageTitle(text: "Trips", leading: CardRowMetrics.listMargin + CardRowMetrics.contentInset)

            ForEach(trips) { trip in
                Button {
                    path.append(trip)
                } label: {
                    TripRowCard(trip: trip)
                }
                .buttonStyle(.plain)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: Space.s, leading: CardRowMetrics.listMargin,
                                          bottom: Space.s, trailing: CardRowMetrics.listMargin))
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) { deletingTrip = trip } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    .tint(Theme.danger)
                }
                .swipeActions(edge: .leading) {
                    Button { startRename(trip) } label: {
                        Label("Rename", systemImage: "pencil")
                    }
                    .tint(Theme.accent)
                }
                .contextMenu {
                    Button { startRename(trip) } label: { Label("Rename", systemImage: "pencil") }
                    Button { duplicate(trip) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                    Button(role: .destructive) { deletingTrip = trip } label: { Label("Delete", systemImage: "trash") }
                }
            }
        }
        .listStyle(.plain)
        .pageBackground()
        .inlinePageTitle("Trips")
    }

    private var emptyState: some View {
        VStack(spacing: Space.l) {
            Image(systemName: "suitcase")
                .font(.system(size: 32, weight: .regular))
                .foregroundStyle(Theme.accentText)
                .frame(width: 72, height: 72)
                .background(Theme.accentSoft, in: Circle())
                .accessibilityHidden(true)
            VStack(spacing: Space.s) {
                Text("No trips yet")
                    .font(.appTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text("Create a trip from scratch or start from a template.")
                    .font(.appSubhead)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
            }
            Button("New trip", action: onNewTrip)
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, Space.s)
            Button("Set up essentials", action: onOpenEssentials)
                .buttonStyle(SoftButtonStyle())
        }
        .padding(Space.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var isRenaming: Binding<Bool> {
        Binding(get: { renamingTrip != nil }, set: { if !$0 { renamingTrip = nil } })
    }

    private var isDeleting: Binding<Bool> {
        Binding(get: { deletingTrip != nil }, set: { if !$0 { deletingTrip = nil } })
    }

    private func startRename(_ trip: Trip) {
        renameText = trip.name
        renamingTrip = trip
    }

    private func duplicate(_ trip: Trip) {
        let copy = Trip(name: "\(trip.name) copy", date: trip.date)
        copy.endDate = trip.endDate
        context.insert(copy)
        copy.addDestinations(from: trip)
        copy.addItems(from: trip.items.sorted { $0.createdAt < $1.createdAt })
    }

    private func delete(_ trip: Trip) {
        ReminderScheduler.cancel(for: trip)
        withAnimation { context.delete(trip) }
    }
}

struct TripRowCard: View {
    let trip: Trip

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .firstTextBaseline, spacing: Space.m) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(trip.name)
                        .font(.appHeadline)
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(2)
                    if let details = detailText {
                        Text(details)
                            .font(.appSubhead)
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
                if trip.packBy != nil {
                    Image(systemName: "bell")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                        .accessibilityLabel("Reminder set")
                }
            }

            ProgressBar(value: trip.progress, height: 6)

            HStack(spacing: Space.xs) {
                if trip.isFullyPacked {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13, weight: .semibold))
                }
                Text(statusText)
                    .font(.appCaption)
            }
            .foregroundStyle(trip.isFullyPacked ? Theme.accentText : Theme.textSecondary)
        }
        .card(padding: CardRowMetrics.contentInset)
        .contentShape(RoundedRectangle(cornerRadius: Radius.card))
    }

    /// "Lisbon · Fri, Nov 27 – Mon, Nov 30", or whichever part the trip has.
    private var detailText: String? {
        let parts = [trip.destinationSubtitle, trip.shortDateText].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var statusText: String {
        if trip.items.isEmpty { return "No items yet" }
        if trip.isFullyPacked { return "All packed" }
        return "\(trip.packedCount) of \(trip.items.count) packed"
    }
}
