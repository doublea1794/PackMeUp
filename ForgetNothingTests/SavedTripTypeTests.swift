import Testing
import Foundation
import SwiftData
@testable import ForgetNothing

@MainActor
struct SavedTripTypeTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try ModelContainer(
            for: Trip.self, PackingItem.self, EssentialItem.self, SavedTripType.self, SavedTripTypeItem.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    // MARK: Free limit (the Pro gate)

    @Test func freeUserCanSaveTheFirstTripType() {
        #expect(SavedTripType.canSaveAnother(existingCount: 0, isPro: false))
    }

    @Test func freeUserIsBlockedAtTheLimit() {
        #expect(SavedTripType.freeLimit == 1)
        #expect(!SavedTripType.canSaveAnother(existingCount: 1, isPro: false))
        #expect(!SavedTripType.canSaveAnother(existingCount: 5, isPro: false))
    }

    @Test(arguments: [0, 1, 2, 50])
    func proUserIsNeverBlocked(existingCount: Int) {
        #expect(SavedTripType.canSaveAnother(existingCount: existingCount, isPro: true))
    }

    // MARK: Saving a trip as a type

    private func makeTrip() -> Trip {
        let trip = Trip(name: "Ski weekend")
        context.insert(trip)
        let entries: [(String, ItemCategory)] = [("Ski jacket", .clothes), ("Goggles", .other),
                                                 ("Lift pass", .documents), ("Phone charger", .tech)]
        for (offset, entry) in entries.enumerated() {
            trip.addItem(entry.0, category: entry.1)
            trip.items.last?.createdAt = Date(timeIntervalSince1970: Double(offset))
        }
        trip.items.first { $0.name == "Goggles" }?.isPacked = true
        return trip
    }

    @Test func copiesNamesAndCategoriesInOrder() {
        let type = SavedTripType.make(from: makeTrip(), name: "Skiing")
        context.insert(type)

        #expect(type.name == "Skiing")
        #expect(type.orderedItems.map(\.name) == ["Ski jacket", "Goggles", "Lift pass", "Phone charger"])
        #expect(type.orderedItems.map(\.category) == [.clothes, .other, .documents, .tech])
    }

    @Test func savedTypeIsIndependentOfTheTrip() throws {
        let trip = makeTrip()
        let type = SavedTripType.make(from: trip, name: "Skiing")
        context.insert(type)
        try context.save()

        context.delete(trip)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<SavedTripType>()) == 1)
        #expect(type.items.count == 4)
    }

    @Test func deletingATypeDeletesItsItems() throws {
        let type = SavedTripType.make(from: makeTrip(), name: "Skiing")
        context.insert(type)
        try context.save()

        context.delete(type)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<SavedTripTypeItem>()) == 0)
    }

    @Test func newTripFromTypeStartsUnpacked() {
        let type = SavedTripType.make(from: makeTrip(), name: "Skiing")
        context.insert(type)

        let trip = Trip(name: "Ski weekend 2")
        context.insert(trip)
        for item in type.orderedItems { trip.addItem(item.name, category: item.category) }

        #expect(trip.items.count == 4)
        #expect(trip.packedCount == 0)
    }
}
