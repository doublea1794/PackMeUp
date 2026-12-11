import SwiftUI
import SwiftData
import UserNotifications

@main
struct ForgetNothingApp: App {
    private let notificationDelegate = NotificationDelegate()
    let container: ModelContainer
    @State private var entitlements = Entitlements()
    @State private var bagPolicies = BagPolicyStore.live()

    init() {
        Theme.configureAppearance()
        UNUserNotificationCenter.current().delegate = notificationDelegate

        do {
            container = try ModelContainer(for: Trip.self, PackingItem.self, TripDestination.self, EssentialItem.self,
                                           SavedTripType.self, SavedTripTypeItem.self, CustomCategory.self)
        } catch {
            fatalError("Could not open the trips database: \(error)")
        }
        EssentialItem.seedIfNeeded(in: container.mainContext)
        SavedTripType.seedPresetsIfNeeded(in: container.mainContext)

        // Launch with `-demoData` to fill an empty app with sample trips (used for previews and testing).
        if CommandLine.arguments.contains("-demoData") {
            DemoData.insertIfEmpty(into: container.mainContext)
        }
    }

    var body: some Scene {
        WindowGroup {
            AppShell()
                .font(.appBody)
                .foregroundStyle(Theme.textPrimary)
                .tint(Theme.accentText)
                .environment(entitlements)
                .environment(bagPolicies)
                .task { await entitlements.refreshEntitlements() }
                // Airline policies are Pro only: free users never fetch them.
                .task(id: entitlements.isPro) {
                    if entitlements.isPro { await bagPolicies.refresh() }
                }
        }
        .modelContainer(container)
    }
}

enum DemoData {
    static func insertIfEmpty(into context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<Trip>())) ?? 0
        guard count == 0 else { return }

        let lisbon = Trip(name: "Lisbon weekend", date: Calendar.current.date(byAdding: .day, value: 12, to: .now))
        context.insert(lisbon)
        lisbon.addDestination(DestinationPlace(name: "Lisbon", subtitle: "Portugal", latitude: 38.7223, longitude: -9.1393,
                                               countryCode: "PT", timeZoneIdentifier: "Europe/Lisbon"))
        for (name, category) in TripTemplate.weekend.items { lisbon.addItem(name, category: category) }
        lisbon.items.prefix(4).forEach { $0.isPacked = true }

        lisbon.bringsBags = true
        lisbon.bagPlan = BagPlan(personalItem: 1, carryOn: 1)

        let camping = Trip(name: "Yosemite camping", date: Calendar.current.date(byAdding: .day, value: 40, to: .now))
        context.insert(camping)
        camping.addDestination(DestinationPlace(name: "Yosemite National Park", subtitle: "California, United States",
                                                latitude: 37.8651, longitude: -119.5383,
                                                countryCode: "US", timeZoneIdentifier: "America/Los_Angeles"))
        for (name, category) in TripTemplate.camping.items { camping.addItem(name, category: category) }
    }
}
