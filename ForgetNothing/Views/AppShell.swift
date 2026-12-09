import SwiftUI
import SwiftData
import Observation

enum AppTab: Hashable {
    case trips, account

    var title: String {
        switch self {
        case .trips: "Trips"
        case .account: "Account"
        }
    }

    var symbol: String {
        switch self {
        case .trips: "suitcase"
        case .account: "person.crop.circle"
        }
    }
}

enum AccountRoute: Hashable {
    case essentials
    case tripLists
    case tripList(SavedTripType)
    case categories
}

/// Root of the app: the Trips and Account tabs, with the add button between them in a bottom bar.
///
/// What the add button does depends on the screen in front. A screen that can add something
/// (a trip, Essentials, a trip list) registers its action with `.addButtonAction`. Anywhere else,
/// the button asks which trip to add the item to, or starts a new trip if there are none.
struct AppShell: View {
    @Query(sort: \Trip.createdAt, order: .reverse) private var trips: [Trip]
    @State private var tab: AppTab = .trips
    @State private var tripsPath: [Trip] = []
    @State private var accountPath: [AccountRoute] = []
    @State private var addRouter = AddButtonRouter()
    @State private var showingNewTrip = false
    @State private var showingAddToTrip = false

    var body: some View {
        // A plain stack rather than a bottom safe-area inset: lists inside a NavigationStack don't
        // reliably extend their scroll inset for an outer inset, which hid the last row under the bar.
        VStack(spacing: 0) {
            ZStack {
                tabContent(.trips) {
                    NavigationStack(path: $tripsPath) {
                        TripListView(path: $tripsPath,
                                     onNewTrip: { showingNewTrip = true },
                                     onOpenEssentials: openEssentials)
                    }
                }
                tabContent(.account) {
                    NavigationStack(path: $accountPath) {
                        AccountView()
                    }
                }
            }
            AppTabBar(selection: tab, addLabel: addRouter.label(for: tab) ?? "Add item",
                      onSelect: select, onAdd: addTapped)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .environment(addRouter)
        .sheet(isPresented: $showingNewTrip) {
            NewTripSheet(pastTrips: trips) { trip in
                tab = .trips
                tripsPath = [trip]
            }
        }
        .sheet(isPresented: $showingAddToTrip) {
            AddToTripSheet(trips: trips)
        }
    }

    /// Keeps both tabs alive (so each keeps its scroll position and navigation) and shows one.
    private func tabContent(_ value: AppTab, @ViewBuilder content: () -> some View) -> some View {
        let isActive = tab == value
        return content()
            .environment(\.appTab, value)
            .opacity(isActive ? 1 : 0)
            .allowsHitTesting(isActive)
            .accessibilityHidden(!isActive)
            .zIndex(isActive ? 1 : 0)
    }

    private func select(_ value: AppTab) {
        if tab == value {
            // Tapping the current tab again goes back to its first screen, like a system tab bar.
            withAnimation {
                switch value {
                case .trips: tripsPath = []
                case .account: accountPath = []
                }
            }
        } else {
            tab = value
        }
    }

    private func addTapped() {
        if let action = addRouter.action(for: tab) {
            action()
        } else if trips.isEmpty {
            showingNewTrip = true
        } else {
            showingAddToTrip = true
        }
    }

    private func openEssentials() {
        tab = .account
        accountPath = [.essentials]
    }
}

// MARK: - Bottom bar

struct AppTabBar: View {
    let selection: AppTab
    let addLabel: String
    var onSelect: (AppTab) -> Void
    var onAdd: () -> Void

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            tabButton(.trips)
            addButton
            tabButton(.account)
        }
        .padding(.horizontal, Space.l)
        .padding(.top, Space.xs)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
        .background {
            Theme.surface
                .overlay(alignment: .top) { Theme.border.frame(height: 1) }
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isSelected = selection == tab
        return Button { onSelect(tab) } label: {
            VStack(spacing: 3) {
                Image(systemName: isSelected ? "\(tab.symbol).fill" : tab.symbol)
                    .font(.system(size: 21, weight: .medium))
                    .frame(height: 26)
                Text(tab.title)
                    .font(.inter(11, .semibold, relativeTo: .caption2))
            }
            .foregroundStyle(isSelected ? Theme.accentText : Theme.textSecondary)
            .frame(maxWidth: .infinity, minHeight: 49)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }

    private var addButton: some View {
        Button(action: onAdd) {
            Image(systemName: "plus")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Theme.onAccent)
                .frame(width: 58, height: 58)
                .background(Theme.accent, in: Circle())
                .overlay(Circle().strokeBorder(Theme.surface, lineWidth: 4).padding(-4))
                .shadow(color: Theme.accent.opacity(0.3), radius: 10, x: 0, y: 4)
                .contentShape(Circle())
        }
        .buttonStyle(AddButtonStyle())
        // Lay out at tab height, then lift it so it rises above the bar's top edge.
        .frame(height: 49)
        .offset(y: -16)
        .padding(.horizontal, Space.xl)
        .accessibilityLabel(addLabel)
    }
}

private struct AddButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.4), value: configuration.isPressed)
    }
}

// MARK: - Add button routing

/// Remembers, per tab, what the add button should do for the screen currently in front.
@MainActor
@Observable
final class AddButtonRouter {
    private struct Registration {
        let owner: UUID
        let label: String
        let action: () -> Void
    }

    private var registrations: [AppTab: Registration] = [:]

    func register(owner: UUID, tab: AppTab, label: String, action: @escaping () -> Void) {
        registrations[tab] = Registration(owner: owner, label: label, action: action)
    }

    /// Clears the tab's action only if this screen still owns it. When a screen is pushed, the new
    /// screen appears before the old one disappears, so the old one mustn't clear the new action.
    func unregister(owner: UUID, tab: AppTab) {
        if registrations[tab]?.owner == owner { registrations[tab] = nil }
    }

    func action(for tab: AppTab) -> (() -> Void)? { registrations[tab]?.action }
    func label(for tab: AppTab) -> String? { registrations[tab]?.label }
}

private struct AppTabKey: EnvironmentKey {
    static let defaultValue: AppTab = .trips
}

extension EnvironmentValues {
    /// The tab a view lives in.
    var appTab: AppTab {
        get { self[AppTabKey.self] }
        set { self[AppTabKey.self] = newValue }
    }
}

private struct AddButtonRegistration: ViewModifier {
    let label: String
    let action: () -> Void

    @Environment(AddButtonRouter.self) private var router: AddButtonRouter?
    @Environment(\.appTab) private var tab
    @State private var owner = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear(perform: register)
            .onChange(of: label) { register() }
            .onDisappear { router?.unregister(owner: owner, tab: tab) }
    }

    private func register() {
        router?.register(owner: owner, tab: tab, label: label, action: action)
    }
}

extension View {
    /// Makes the bottom bar's add button run `action` while this screen is in front.
    func addButtonAction(_ label: String, perform action: @escaping () -> Void) -> some View {
        modifier(AddButtonRegistration(label: label, action: action))
    }
}

// MARK: - Add to which trip

/// Opened by the add button when no trip is in front: pick a trip, then add items to it.
struct AddToTripSheet: View {
    let trips: [Trip]

    @Environment(\.dismiss) private var dismiss
    @State private var lastCategory = ItemCategory.clothes.rawValue

    var body: some View {
        NavigationStack {
            List(trips) { trip in
                NavigationLink(value: trip) {
                    HStack(spacing: Space.m) {
                        CategoryChip(symbol: "suitcase", size: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(trip.name).font(.appBody).foregroundStyle(Theme.textPrimary)
                            Text(subtitle(for: trip)).font(.appCaption).foregroundStyle(Theme.textSecondary)
                        }
                    }
                    .frame(minHeight: 48)
                }
                .listRowBackground(Theme.surface)
            }
            .listStyle(.insetGrouped)
            .pageBackground()
            .navigationTitle("Add to which trip?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.textPrimary)
                }
            }
            .navigationDestination(for: Trip.self) { trip in
                AddItemForm(title: trip.name, initialCategory: lastCategory, onDone: { dismiss() }) { item in
                    lastCategory = item.categoryKey
                    trip.addItem(item.name, categoryKey: item.categoryKey, quantity: item.quantity)
                }
            }
        }
        .addItemPresentation()
    }

    private func subtitle(for trip: Trip) -> String {
        let count = "\(trip.items.count) item\(trip.items.count == 1 ? "" : "s")"
        guard let date = trip.shortDateText else { return count }
        return "\(date) · \(count)"
    }
}
