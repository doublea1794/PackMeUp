import SwiftUI
import SwiftData

struct TripListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Trip.createdAt, order: .reverse) private var trips: [Trip]
    @Query private var essentials: [EssentialItem]
    @State private var showingEssentials = false
    @State private var showingPrivacy = false

    @State private var path: [Trip] = []
    @State private var showingNewTrip = false
    @State private var renamingTrip: Trip?
    @State private var renameText = ""
    @State private var deletingTrip: Trip?
    @State private var showingPaywall = false

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if trips.isEmpty {
                    emptyState
                } else {
                    tripList
                }
            }
            .background(Theme.background)
            .navigationTitle("Trips")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showingPaywall = true } label: {
                        // An HStack rather than a Label: toolbars collapse Labels to just the icon.
                        HStack(spacing: Space.xs) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 15, weight: .semibold))
                            Text("Pro")
                                .font(.inter(15, .semibold, relativeTo: .subheadline))
                        }
                        .foregroundStyle(Theme.accentText)
                        .padding(.horizontal, Space.xs)
                        .fixedSize()
                    }
                    .accessibilityLabel("Forget Nothing Pro")
                }
                if !trips.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            showingNewTrip = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 17, weight: .semibold))
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                        .foregroundStyle(Theme.onAccent)
                        .accessibilityLabel("New trip")
                    }
                }
            }
            .navigationDestination(for: Trip.self) { trip in
                TripDetailView(trip: trip)
            }
            .navigationDestination(isPresented: $showingEssentials) {
                EssentialsView()
            }
            .sheet(isPresented: $showingPaywall) {
                ProPaywallView()
            }
            .sheet(isPresented: $showingPrivacy) {
                PrivacyPolicyView()
            }
            .sheet(isPresented: $showingNewTrip) {
                NewTripSheet(pastTrips: trips) { trip in
                    path.append(trip)
                }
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
    }

    private var tripList: some View {
        List {
            Button { showingEssentials = true } label: {
                EssentialsCard(count: essentials.count)
            }
            .buttonStyle(.plain)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: Space.s, leading: Space.l, bottom: Space.m, trailing: Space.l))

            ForEach(trips) { trip in
                Button {
                    path.append(trip)
                } label: {
                    TripRowCard(trip: trip)
                }
                .buttonStyle(.plain)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: Space.s, leading: Space.l, bottom: Space.s, trailing: Space.l))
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

            Button("Privacy Policy") { showingPrivacy = true }
                .font(.appCaption)
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .padding(.top, Space.s)
        }
        .listStyle(.plain)
        .pageBackground()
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
            Button("New trip") { showingNewTrip = true }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, Space.s)
            Button("Set up essentials") { showingEssentials = true }
                .buttonStyle(SoftButtonStyle())
            Button("Privacy Policy") { showingPrivacy = true }
                .font(.appCaption)
                .foregroundStyle(Theme.textSecondary)
                .frame(minHeight: 44)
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
        for item in trip.items.sorted(by: { $0.createdAt < $1.createdAt }) {
            copy.addItem(item.name, category: item.category)
        }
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
                    if let dateText = trip.shortDateText {
                        Text(dateText)
                            .font(.appSubhead)
                            .foregroundStyle(Theme.textSecondary)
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
        .card(padding: Space.l + Space.xs)
        .contentShape(RoundedRectangle(cornerRadius: Radius.card))
    }

    private var statusText: String {
        if trip.items.isEmpty { return "No items yet" }
        if trip.isFullyPacked { return "All packed" }
        return "\(trip.packedCount) of \(trip.items.count) packed"
    }
}
