import Testing
import Foundation
import SwiftData
@testable import ForgetNothing

/// Trip destinations: order, reordering, removing, copying, and the summary line.
@MainActor
struct DestinationTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try ModelContainer(
            for: Trip.self, PackingItem.self, TripDestination.self, EssentialItem.self,
            SavedTripType.self, SavedTripTypeItem.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func trip(with names: [String]) -> Trip {
        let trip = Trip(name: "Trip")
        context.insert(trip)
        for name in names { trip.addDestination(DestinationPlace(name: name)) }
        return trip
    }

    @Test func destinationsKeepTheOrderTheyWereAdded() {
        let trip = trip(with: ["Lisbon", "Porto", "Madrid"])
        #expect(trip.orderedDestinations.map(\.name) == ["Lisbon", "Porto", "Madrid"])
    }

    @Test func movingADestinationRenumbersTheOrder() {
        let trip = trip(with: ["Lisbon", "Porto", "Madrid"])
        trip.moveDestinations(from: [2], to: 0) // Madrid first
        #expect(trip.orderedDestinations.map(\.name) == ["Madrid", "Lisbon", "Porto"])
        trip.moveDestinations(from: [0], to: 3) // Madrid last again
        #expect(trip.orderedDestinations.map(\.name) == ["Lisbon", "Porto", "Madrid"])
        #expect(trip.orderedDestinations.map(\.order) == [0, 1, 2])
    }

    @Test func movingSeveralDestinationsKeepsTheirOrder() {
        let trip = trip(with: ["A", "B", "C", "D"])
        trip.moveDestinations(from: [0, 2], to: 4) // A and C to the end
        #expect(trip.orderedDestinations.map(\.name) == ["B", "D", "A", "C"])
    }

    @Test func removingADestinationDeletesIt() throws {
        let trip = trip(with: ["Lisbon", "Porto"])
        trip.removeDestination(trip.orderedDestinations[0])
        try context.save()
        #expect(trip.orderedDestinations.map(\.name) == ["Porto"])
        #expect(try context.fetchCount(FetchDescriptor<TripDestination>()) == 1)
    }

    @Test func deletingATripDeletesItsDestinations() throws {
        let trip = trip(with: ["Lisbon", "Porto"])
        try context.save()
        context.delete(trip)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<TripDestination>()) == 0)
    }

    @Test func addingAfterARemovalGoesLast() {
        let trip = trip(with: ["Lisbon", "Porto"])
        trip.removeDestination(trip.orderedDestinations[0])
        trip.addDestination(DestinationPlace(name: "Madrid"))
        #expect(trip.orderedDestinations.map(\.name) == ["Porto", "Madrid"])
    }

    @Test func copyingATripCopiesItsDestinationsAndDetails() {
        let source = Trip(name: "Lisbon")
        context.insert(source)
        let lisbon = DestinationPlace(name: "Lisbon", subtitle: "Portugal", latitude: 38.72, longitude: -9.14,
                                      countryCode: "PT", timeZoneIdentifier: "Europe/Lisbon")
        source.addDestination(lisbon)
        source.addDestination(DestinationPlace(name: "Sintra"))

        let copy = Trip(name: "Lisbon copy")
        context.insert(copy)
        copy.addDestinations(from: source)

        #expect(copy.orderedDestinations.map(\.place) == [lisbon, DestinationPlace(name: "Sintra")])
        #expect(source.destinations.count == 2) // the source keeps its own
        #expect(copy.orderedDestinations[0].hasCoordinates)
        #expect(!copy.orderedDestinations[1].hasCoordinates)
    }

    @Test func summaryNamesUpToThreeDestinations() {
        #expect(trip(with: []).destinationSummary == nil)
        #expect(trip(with: ["Lisbon"]).destinationSummary == "Lisbon")
        let two = trip(with: ["Lisbon", "Porto"]).destinationSummary ?? ""
        #expect(two.contains("Lisbon") && two.contains("Porto"))
        let three = trip(with: ["Lisbon", "Porto", "Madrid"]).destinationSummary ?? ""
        #expect(three.contains("Madrid"))
    }

    @Test func summaryShortensFourOrMore() {
        let summary = trip(with: ["Lisbon", "Porto", "Madrid", "Seville"]).destinationSummary ?? ""
        #expect(summary.hasPrefix("Lisbon, Porto"))
        #expect(summary.contains("2 more"))
        #expect(!summary.contains("Madrid"))
    }

    @Test func subtitleSkipsADestinationThatRepeatsTheTripName() {
        let named = trip(with: ["Lisbon"])
        named.name = "lisbon "
        #expect(named.destinationSubtitle == nil)
        #expect(named.destinationSummary == "Lisbon") // still there for anything else that needs it

        named.name = "Lisbon weekend"
        #expect(named.destinationSubtitle == "Lisbon")
        #expect(trip(with: []).destinationSubtitle == nil)
    }
}
