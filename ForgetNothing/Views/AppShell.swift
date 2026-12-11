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
    case bags
    case categories
}

/// Root of the app: the Trips and Account tabs, with the add button between them in a bottom bar.
///
/// The add button opens a menu: New trip, or Add item. Where an item goes depends on the screen in
/// front. A screen that holds items (a trip, Essentials, a trip list) registers itself with
/// `.addItemDestination`. Anywhere else, Add item asks which trip to add to.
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
                            .navigationBarDrop()
                    }
                }
                tabContent(.account) {
                    NavigationStack(path: $accountPath) {
                        AccountView()
                            .navigationBarDrop()
                    }
                }
            }
            AppTabBar(selection: tab,
                      addItemSubtitle: addItemSubtitle,
                      canAddItem: addRouter.action(for: tab) != nil || !trips.isEmpty,
                      onSelect: select,
                      onNewTrip: { showingNewTrip = true },
                      onAddItem: addItem)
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

    private func addItem() {
        if let action = addRouter.action(for: tab) {
            action()
        } else if !trips.isEmpty {
            showingAddToTrip = true
        }
    }

    /// Says where Add item puts the item, under its title in the menu.
    private var addItemSubtitle: String {
        if let destination = addRouter.destination(for: tab) { return "To \(destination)" }
        return trips.isEmpty ? "Make a trip first" : "Choose a trip"
    }

    private func openEssentials() {
        tab = .account
        accountPath = [.essentials]
    }
}

extension View {
    /// Lowers the bar of the navigation stack this view is the root of (back button, menu button and
    /// small title) a little, so its buttons don't crowd the status bar. The bar is still the
    /// system's; it just starts lower, and every screen pushed onto the stack gets the same bar.
    func navigationBarDrop(_ amount: CGFloat = Space.s) -> some View {
        background(NavigationBarDrop(amount: amount).frame(width: 0, height: 0).accessibilityHidden(true))
    }
}

/// SwiftUI places a navigation stack's bar right under the status bar and ignores safe-area padding
/// around the stack, so this reaches the stack's UIKit navigation controller and adds a little to
/// the top of its safe area. The bar, and the content under it, start that much lower.
private struct NavigationBarDrop: UIViewControllerRepresentable {
    let amount: CGFloat

    func makeUIViewController(context: Context) -> Controller { Controller(amount: amount) }
    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.amount = amount
        controller.apply()
    }

    final class Controller: UIViewController {
        var amount: CGFloat

        init(amount: CGFloat) {
            self.amount = amount
            super.init(nibName: nil, bundle: nil)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            apply()
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            apply()
        }

        func apply() {
            guard let navigation = navigationController,
                  navigation.additionalSafeAreaInsets.top != amount else { return }
            navigation.additionalSafeAreaInsets.top = amount
        }
    }
}

// MARK: - Bottom bar

struct AppTabBar: View {
    let selection: AppTab
    let addItemSubtitle: String
    let canAddItem: Bool
    var onSelect: (AppTab) -> Void
    var onNewTrip: () -> Void
    var onAddItem: () -> Void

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

    /// A clear slot the height of a tab holds the button's place in the bar. The button sits over it,
    /// raised by layout rather than an offset so it pokes above the bar's top edge. The menu grows out
    /// of the button's laid-out frame, so that frame has to be where the button is drawn.
    private var addButton: some View {
        Color.clear
            .frame(width: AddButtonLabel.diameter, height: 49)
            .overlay {
                ZStack {
                    // The shadow sits under the menu's label, not in it. As the menu closes, the system
                    // briefly shows the label cut to its square frame, and a shadow inside it showed up
                    // as a gray box. The disc is a little smaller than the label, so it stays hidden
                    // when the label shrinks under a press.
                    Circle()
                        .fill(Theme.surface)
                        .frame(width: AddButtonLabel.diameter - 6, height: AddButtonLabel.diameter - 6)
                        .shadow(color: Theme.accent.opacity(0.3), radius: 10, x: 0, y: 4)
                        .accessibilityHidden(true)
                    addMenu
                }
                .alignmentGuide(VerticalAlignment.center) { d in d[VerticalAlignment.center] + 16 }
            }
            .padding(.horizontal, Space.xl)
    }

    private var addMenu: some View {
        Menu {
            Button(action: onNewTrip) {
                Label("New trip", systemImage: "suitcase")
            }
            // In a menu, a Text after the Label shows as the subtitle.
            Button(action: onAddItem) {
                Label("Add item", systemImage: "checklist")
                Text(addItemSubtitle)
            }
            .disabled(!canAddItem)
        } label: {
            AddButtonLabel()
        }
        // Keep the order as written, so Add item sits next to the button.
        .menuOrder(.fixed)
        .menuStyle(.button)
        .buttonStyle(AddButtonStyle())
        .accessibilityLabel("Add")
        .accessibilityHint("New trip or add an item")
    }
}

/// The evergreen + inside a white ring, drawn within the label's frame. Its shadow is drawn
/// separately, under the menu (see `addButton`).
private struct AddButtonLabel: View {
    static let diameter: CGFloat = 66

    var body: some View {
        ZStack {
            Circle().fill(Theme.surface)
            Circle().fill(Theme.accent).padding(4)
            Image(systemName: "plus")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Theme.onAccent)
        }
        .frame(width: Self.diameter, height: Self.diameter)
        .contentShape(Circle())
        // The menu grows out of this shape as it opens and shrinks back into it as it closes.
        .contentShape(.contextMenuPreview, Circle())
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

/// Remembers, per tab, where the add menu's Add item goes for the screen currently in front.
@MainActor
@Observable
final class AddButtonRouter {
    private struct Registration {
        let owner: UUID
        let destination: String
        let action: () -> Void
    }

    private var registrations: [AppTab: Registration] = [:]

    func register(owner: UUID, tab: AppTab, destination: String, action: @escaping () -> Void) {
        registrations[tab] = Registration(owner: owner, destination: destination, action: action)
    }

    /// Clears the tab's action only if this screen still owns it. When a screen is pushed, the new
    /// screen appears before the old one disappears, so the old one mustn't clear the new action.
    func unregister(owner: UUID, tab: AppTab) {
        if registrations[tab]?.owner == owner { registrations[tab] = nil }
    }

    func action(for tab: AppTab) -> (() -> Void)? { registrations[tab]?.action }
    func destination(for tab: AppTab) -> String? { registrations[tab]?.destination }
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

private struct AddItemRegistration: ViewModifier {
    let destination: String
    let action: () -> Void

    @Environment(AddButtonRouter.self) private var router: AddButtonRouter?
    @Environment(\.appTab) private var tab
    @State private var owner = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear(perform: register)
            .onChange(of: destination) { register() }
            .onDisappear { router?.unregister(owner: owner, tab: tab) }
    }

    private func register() {
        router?.register(owner: owner, tab: tab, destination: destination, action: action)
    }
}

extension View {
    /// While this screen is in front, the add menu's Add item runs `action`, and its subtitle
    /// reads "To `destination`".
    func addItemDestination(_ destination: String, perform action: @escaping () -> Void) -> some View {
        modifier(AddItemRegistration(destination: destination, action: action))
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
