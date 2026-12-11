import Testing
import Foundation
import SwiftData
@testable import ForgetNothing

/// The user's bags, putting a trip's items into them, and their sizes and weights.
@MainActor
struct BagTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try ModelContainer(
            for: Trip.self, PackingItem.self, TripDestination.self, Bag.self, EssentialItem.self,
            SavedTripType.self, SavedTripTypeItem.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func trip(_ name: String = "Lisbon weekend", items: [String]) -> Trip {
        let trip = Trip(name: name)
        context.insert(trip)
        for (offset, item) in items.enumerated() {
            trip.addItem(item, category: .clothes).createdAt = Date(timeIntervalSince1970: Double(offset))
        }
        return trip
    }

    private func bag(_ name: String, _ kind: BagKind = .carryOn, order: Int = 0) -> Bag {
        let bag = Bag(name: name, kind: kind, order: order)
        context.insert(bag)
        return bag
    }

    private func item(_ name: String, in trip: Trip) -> PackingItem {
        trip.items.first { $0.name == name }!
    }

    @Test func itemsGoIntoABagAndTheRestStayInNone() {
        let trip = trip(items: ["Passport", "Socks", "Charger"])
        let carryOn = bag("Carry-on")
        trip.move([item("Passport", in: trip), item("Charger", in: trip)], to: carryOn)

        #expect(trip.items(inBag: carryOn).map(\.name) == ["Passport", "Charger"])
        #expect(trip.items(inBag: nil).map(\.name) == ["Socks"])
    }

    @Test func aBagListsUnpackedItemsFirst() {
        let trip = trip(items: ["Passport", "Socks", "Charger"])
        let carryOn = bag("Carry-on")
        trip.move(trip.items, to: carryOn)
        item("Passport", in: trip).isPacked = true

        #expect(trip.items(inBag: carryOn).map(\.name) == ["Socks", "Charger", "Passport"])
    }

    @Test func movingTakesAnItemOutOfItsOldBag() {
        let trip = trip(items: ["Boots"])
        let carryOn = bag("Carry-on"), checked = bag("Checked", .checked, order: 1)
        trip.move(trip.items, to: carryOn)
        trip.move(trip.items, to: checked)

        #expect(trip.items(inBag: carryOn).isEmpty)
        #expect(trip.items(inBag: checked).map(\.name) == ["Boots"])
        trip.move(trip.items, to: nil)
        #expect(trip.items(inBag: nil).map(\.name) == ["Boots"])
    }

    @Test func aTripOnlyMovesItsOwnItems() {
        let lisbon = trip(items: ["Passport"])
        let camping = trip("Camping", items: ["Tent"])
        let carryOn = bag("Carry-on")
        lisbon.move(camping.items, to: carryOn)

        #expect(camping.items.allSatisfy { $0.bag == nil })
    }

    @Test func oneBagHoldsItemsFromSeveralTrips() {
        let lisbon = trip(items: ["Passport"])
        let camping = trip("Camping", items: ["Tent"])
        let backpack = bag("Backpack", .personalItem)
        lisbon.move(lisbon.items, to: backpack)
        camping.move(camping.items, to: backpack)

        #expect(backpack.items.count == 2)
        #expect(lisbon.items(inBag: backpack).map(\.name) == ["Passport"])
        #expect(camping.items(inBag: backpack).map(\.name) == ["Tent"])
    }

    @Test func deletingABagKeepsItsItemsInNoBag() throws {
        let trip = trip(items: ["Passport", "Socks"])
        let carryOn = bag("Carry-on")
        trip.move(trip.items, to: carryOn)
        try context.save()

        context.delete(carryOn)
        try context.save()

        #expect(trip.items.count == 2)
        #expect(trip.items(inBag: nil).count == 2)
        #expect(try context.fetchCount(FetchDescriptor<Bag>()) == 0)
    }

    @Test func deletingATripKeepsTheBags() throws {
        let trip = trip(items: ["Passport"])
        let carryOn = bag("Carry-on")
        trip.move(trip.items, to: carryOn)
        try context.save()

        context.delete(trip)
        try context.save()

        #expect(try context.fetchCount(FetchDescriptor<Bag>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<PackingItem>()) == 0)
    }

    @Test func copyingATripKeepsEachItemsBag() {
        let source = trip(items: ["Passport", "Socks", "Boots"])
        let carryOn = bag("Carry-on"), checked = bag("Checked", .checked, order: 1)
        source.move([item("Passport", in: source)], to: carryOn)
        source.move([item("Boots", in: source)], to: checked)
        source.items.forEach { $0.isPacked = true }

        let copy = Trip(name: "Lisbon again")
        context.insert(copy)
        copy.addItems(copyingFrom: source)

        #expect(copy.items(inBag: carryOn).map(\.name) == ["Passport"])
        #expect(copy.items(inBag: checked).map(\.name) == ["Boots"])
        #expect(copy.items(inBag: nil).map(\.name) == ["Socks"])
        #expect(copy.packedCount == 0)
        #expect(source.items.count == 3) // the source keeps its own
    }

    @Test func sharedContentsNameTheBagAndTripAndListItemsInOrder() {
        let trip = trip(items: ["Passport", "T-shirt", "Socks"])
        let carryOn = bag("Carry-on")
        item("T-shirt", in: trip).quantity = 3
        trip.move([item("Passport", in: trip), item("T-shirt", in: trip)], to: carryOn)

        #expect(trip.contentsText(of: carryOn) == "Carry-on · Lisbon weekend\n• Passport\n• T-shirt ×3")
    }

    @Test func reorderingRenumbersBags() {
        let bags = [bag("Backpack", order: 0), bag("Carry-on", order: 1), bag("Checked", order: 2)]
        Bag.reorder(bags, from: [2], to: 0)
        #expect(bags.sorted { $0.order < $1.order }.map(\.name) == ["Checked", "Backpack", "Carry-on"])
    }

    @Test func aBagWithNoNameUsesItsKind() {
        #expect(bag("  ", .checked).displayName == "Checked bag")
        #expect(bag("Big red one", .checked).displayName == "Big red one")
    }

    @Test func summaryShowsWhicheverMeasurementsAreSet() {
        let carryOn = bag("Grey suitcase")
        #expect(carryOn.summary(metric: true) == "Carry-on")

        carryOn.lengthCm = 55; carryOn.widthCm = 40
        #expect(carryOn.sizeText(metric: true) == nil) // all three sides or nothing

        carryOn.depthCm = 23
        carryOn.emptyWeightGrams = 3000
        #expect(carryOn.summary(metric: true) == "Carry-on · 55 × 40 × 23 cm · 3 kg")
    }

    @Test func summarySkipsTheKindWhenTheNameSaysIt() {
        let unnamed = bag("", .checked)
        #expect(unnamed.summary(metric: true) == "")
        unnamed.emptyWeightGrams = 4000
        #expect(unnamed.summary(metric: true) == "4 kg")
        #expect(bag("carry-on").summary(metric: true) == "")
    }

    @Test func usUnitsAreInchesAndPounds() {
        let carryOn = bag("Grey suitcase")
        carryOn.lengthCm = 55.88; carryOn.widthCm = 35.56; carryOn.depthCm = 22.86 // 22 × 14 × 9 in
        carryOn.emptyWeightGrams = 2268 // 5 lb
        #expect(carryOn.summary(metric: false) == "Carry-on · 22 × 14 × 9 in · 5 lb")
    }

    @Test func typedMeasurementsConvertToMetric() {
        #expect(LuggageUnits.centimeters(fromDisplay: 22, metric: false) == 55.88)
        #expect(LuggageUnits.grams(fromDisplay: 5, metric: false) == 2268)
        #expect(LuggageUnits.grams(fromDisplay: 2.3, metric: true) == 2300)
        #expect(LuggageUnits.centimeters(fromDisplay: 55, metric: true) == 55)
    }

    @Test func emptyZeroOrUnreadableMeasurementsAreNone() {
        #expect(LuggageUnits.parse("") == nil)
        #expect(LuggageUnits.parse("0") == nil)
        #expect(LuggageUnits.parse("abc") == nil)
        #expect(LuggageUnits.parse(" 23 ") == 23)
    }
}
