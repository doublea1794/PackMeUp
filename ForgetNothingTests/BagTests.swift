import Testing
import Foundation
import SwiftData
@testable import ForgetNothing

/// A trip's bag counts, and the Pro check against an airline's included bags.
@MainActor
struct BagTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try ModelContainer(
            for: Trip.self, PackingItem.self, TripDestination.self, EssentialItem.self,
            SavedTripType.self, SavedTripTypeItem.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private var delta: AirlineBagPolicy { AirlineBagPolicy.bundled("DL")! }
    private var spirit: AirlineBagPolicy { AirlineBagPolicy.bundled("NK")! }

    @Test func newTripsHaveNoBags() {
        let trip = Trip(name: "Lisbon")
        context.insert(trip)
        #expect(!trip.bringsBags)
        #expect(trip.bagPlan.isEmpty)
        #expect(trip.airline == nil)
    }

    @Test func bagPlanRoundTripsThroughTheTrip() {
        let trip = Trip(name: "Lisbon")
        context.insert(trip)
        trip.bringsBags = true
        trip.bagPlan = BagPlan(personalItem: 1, carryOn: 2, checked: 1, oversize: 1)

        #expect(trip.bagPlan == BagPlan(personalItem: 1, carryOn: 2, checked: 1, oversize: 1))
        #expect(trip.bagPlan.total == 5)
        #expect(trip.bringsBags)
    }

    @Test func anEmptyPlanTurnsBagsOff() {
        let trip = Trip(name: "Lisbon")
        context.insert(trip)
        trip.bringsBags = true
        trip.bagPlan = BagPlan()
        #expect(!trip.bringsBags)
    }

    @Test func countsStayWithinRange() {
        var plan = BagPlan()
        plan[.checked] = 20
        plan[.carryOn] = -1
        #expect(plan.checked == BagPlan.maxPerKind)
        #expect(plan.carryOn == 0)
    }

    @Test func summaryListsKindsInOrderAndPluralizes() {
        #expect(BagPlan().summary == nil)
        #expect(BagPlan(personalItem: 1, carryOn: 2).summary == "1 backpack · 2 small suitcases")
        #expect(BagPlan(checked: 1, oversize: 2).summary == "1 large suitcase · 2 other bags")
        let named = BagPlan(checked: 1, custom: [CustomBag(name: "Golf clubs"), CustomBag(name: "Stroller", count: 2)])
        #expect(named.summary == "1 large suitcase · Golf clubs · Stroller ×2")
    }

    @Test func customBagsRoundTripThroughTheTrip() {
        let trip = Trip(name: "Pebble Beach")
        context.insert(trip)
        var plan = BagPlan(carryOn: 1)
        plan.addCustom(named: "  Golf clubs  ")
        plan.addCustom(named: "   ") // blank names are ignored
        trip.bringsBags = true
        trip.bagPlan = plan

        #expect(trip.customBags.map(\.name) == ["Golf clubs"])
        #expect(trip.bagPlan == plan)
        #expect(trip.bagPlan.total == 2)
    }

    @Test func onlyCustomBagsStillCountAsBags() {
        var plan = BagPlan()
        plan.addCustom(named: "Stroller")
        #expect(!plan.isEmpty)
        plan.custom[0].count = 0
        #expect(plan.isEmpty)
        #expect(plan.withoutEmptyCustomBags.custom.isEmpty)
    }

    @Test func airlineShowsOnlyForFlyingOrUnsetTrips() {
        let trip = Trip(name: "Road trip")
        context.insert(trip)
        #expect(trip.showsAirline) // trips made before the choice keep their airline
        trip.travelMode = .land
        #expect(!trip.showsAirline)
        #expect(trip.travelModeRaw == "land")
        trip.travelMode = .sea
        #expect(!trip.showsAirline)
        trip.travelMode = .air
        #expect(trip.showsAirline)
    }

    @Test func customBagsAreLeftOutOfTheAirlineCheck() {
        let plan = BagPlan(carryOn: 1, custom: [CustomBag(name: "Golf clubs")])
        let check = BagCheck(plan: plan, policy: delta)
        #expect(check.lines.map(\.kind) == [.carryOn])
        #expect(check.isAllIncluded)
    }

    @Test func airlineIsStoredByCode() {
        let trip = Trip(name: "Lisbon")
        context.insert(trip)
        trip.airline = Airline.named("DL")
        #expect(trip.airlineCode == "DL")
        #expect(trip.airline?.name == "Delta")
        trip.airlineCode = "ZZ" // no longer in the list
        #expect(trip.airline == nil)
    }

    @Test func duplicatingATripKeepsItsBagsAndAirline() {
        let source = Trip(name: "Lisbon")
        context.insert(source)
        source.bringsBags = true
        source.bagPlan = BagPlan(personalItem: 1, checked: 2)
        source.airline = Airline.named("DL")
        source.travelMode = .air

        let copy = Trip(name: "Lisbon again")
        context.insert(copy)
        copy.copyBags(from: source)

        #expect(copy.bringsBags)
        #expect(copy.bagPlan == source.bagPlan)
        #expect(copy.airlineCode == "DL")
        #expect(copy.travelMode == .air)
    }

    @Test func bagsWithinTheFareAreIncluded() {
        let check = BagCheck(plan: BagPlan(personalItem: 1, carryOn: 1), policy: delta)
        #expect(check.isAllIncluded)
        #expect(check.paidBags == 0)
        #expect(check.headline == "Your bags are included")
        #expect(check.lines.map(\.kind) == [.personalItem, .carryOn])
    }

    @Test func checkedAndOversizeBagsCostExtraOnAStandardFare() {
        let check = BagCheck(plan: BagPlan(carryOn: 1, checked: 2, oversize: 1), policy: delta)
        #expect(!check.isAllIncluded)
        #expect(check.paidBags == 3)
        #expect(check.headline == "You'll likely pay for 3 bags")
        #expect(check.lines.first { $0.kind == .carryOn }?.verdict == "Included")
        #expect(check.lines.first { $0.kind == .checked }?.verdict == "Expect a fee")
        #expect(check.lines.first { $0.kind == .oversize }?.verdict == "Expect a fee")
    }

    @Test func aCarryOnCostsExtraWhenTheFareHasNone() {
        let check = BagCheck(plan: BagPlan(personalItem: 1, carryOn: 1), policy: spirit)
        #expect(check.paidBags == 1)
        #expect(check.headline == "You'll likely pay for 1 bag")
        #expect(check.lines.first { $0.kind == .carryOn }?.verdict == "Not included: expect a fee")
    }

    @Test func extraPersonalItemsDontCountAsPaidBags() {
        let check = BagCheck(plan: BagPlan(personalItem: 2), policy: delta)
        #expect(!check.isAllIncluded)
        #expect(check.paidBags == 0)
        #expect(check.headline == "Too many backpacks")
    }

    @Test func airlinesAreUniqueAndAlphabetical() {
        for (codes, names) in [(Airline.directory.map(\.code), Airline.directory.map(\.name)),
                               (AirlineBagPolicy.bundled.map(\.code), AirlineBagPolicy.bundled.map(\.name))] {
            #expect(Set(codes).count == codes.count)
            #expect(names == names.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending })
        }
    }

    @Test func theDirectoryIsBundledAndCoversTheFallback() {
        #expect(Airline.directory.count > AirlineBagPolicy.bundled.count)
        for policy in AirlineBagPolicy.bundled {
            #expect(Airline.named(policy.code)?.name == policy.name)
        }
    }
}
