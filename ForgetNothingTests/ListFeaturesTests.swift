import Testing
import Foundation
import SwiftData
@testable import ForgetNothing

/// Quantities, custom categories and the editable preset lists.
@MainActor
struct ListFeaturesTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try ModelContainer(
            for: Trip.self, PackingItem.self, EssentialItem.self, SavedTripType.self, SavedTripTypeItem.self,
            CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    // MARK: Quantity

    @Test func newItemsDefaultToOne() {
        let trip = Trip(name: "Trip")
        context.insert(trip)
        trip.addItem("Socks", category: .clothes)
        #expect(trip.items.first?.quantity == 1)
    }

    @Test func quantityIsNeverBelowOne() {
        let trip = Trip(name: "Trip")
        context.insert(trip)
        trip.addItem("Socks", categoryKey: "clothes", quantity: 0)
        #expect(trip.items.first?.quantity == 1)
    }

    @Test func quantityCarriesIntoSavedTypesAndBack() {
        let trip = Trip(name: "Trip")
        context.insert(trip)
        trip.addItem("Socks", categoryKey: "clothes", quantity: 4)
        let type = SavedTripType.make(from: trip, name: "Type")
        context.insert(type)
        #expect(type.orderedItems.first?.quantity == 4)

        let next = Trip(name: "Next")
        context.insert(next)
        next.addItems(from: type.orderedItems)
        #expect(next.items.first?.quantity == 4)
    }

    @Test func essentialsKeepTheirQuantity() {
        let essential = EssentialItem(name: "Contact lenses", categoryKey: "toiletries", quantity: 6)
        context.insert(essential)
        let trip = Trip(name: "Trip")
        context.insert(trip)
        #expect(trip.addEssentials([essential]) == 1)
        #expect(trip.items.first?.quantity == 6)
    }

    // MARK: Custom categories

    @Test func customCategoriesSitBeforeOther() {
        let kids = CustomCategory(name: "Kids", symbol: "heart")
        context.insert(kids)
        let catalog = CategoryCatalog(custom: [kids])
        #expect(catalog.all.map(\.title) == ["Clothes", "Toiletries", "Tech", "Documents", "Kids", "Other"])
    }

    @Test func itemsGroupUnderTheirCustomCategory() {
        let kids = CustomCategory(name: "Kids")
        context.insert(kids)
        let trip = Trip(name: "Trip")
        context.insert(trip)
        trip.addItem("Stroller", categoryKey: kids.key)
        trip.addItem("Shirt", category: .clothes)

        let catalog = CategoryCatalog(custom: [kids])
        #expect(catalog.used(by: trip.items).map(\.title) == ["Clothes", "Kids"])
        #expect(trip.items(in: kids.key, catalog: catalog).map(\.name) == ["Stroller"])
    }

    @Test func unknownCategoryKeysShowUnderOther() {
        let catalog = CategoryCatalog(custom: [])
        #expect(catalog.resolvedKey("custom:missing") == "other")
        #expect(catalog.option(for: "custom:missing").title == "Other")
    }

    @Test func deletingACategoryMovesItsItemsToOther() throws {
        let kids = CustomCategory(name: "Kids")
        context.insert(kids)
        let trip = Trip(name: "Trip")
        context.insert(trip)
        trip.addItem("Stroller", categoryKey: kids.key)
        let essential = EssentialItem(name: "Snacks", categoryKey: kids.key)
        context.insert(essential)
        try context.save()

        CustomCategory.delete(kids, in: context)
        try context.save()

        #expect(trip.items.first?.categoryRaw == "other")
        #expect(essential.categoryRaw == "other")
        #expect(try context.fetchCount(FetchDescriptor<CustomCategory>()) == 0)
    }

    @Test func categoryNamesMustBeUnique() {
        let kids = CustomCategory(name: "Kids")
        context.insert(kids)
        let catalog = CategoryCatalog(custom: [kids])
        #expect(catalog.isNameTaken("kids"))
        #expect(catalog.isNameTaken(" Clothes "))
        #expect(!catalog.isNameTaken("Kids", excluding: kids))
        #expect(!catalog.isNameTaken("Ski gear"))
    }

    // MARK: Category icons

    @Test func builtInIconChoiceIsKeptAndCanGoBack() throws {
        let suite = "icons-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let icons = BuiltInCategoryIcons(defaults: defaults)
        #expect(icons.symbol(for: .tech) == "bolt")
        icons.set("headphones", for: .tech)
        #expect(icons.symbol(for: .tech) == "headphones")
        #expect(BuiltInCategoryIcons(defaults: defaults).symbol(for: .tech) == "headphones") // survives a relaunch

        icons.set("bolt", for: .tech) // picking the default again forgets the choice
        #expect(BuiltInCategoryIcons(defaults: defaults).symbol(for: .tech) == "bolt")
        #expect(defaults.dictionary(forKey: "builtInCategoryIcons")?.isEmpty == true)
    }

    @Test func changingACustomCategoryIconShowsEverywhere() {
        let kids = CustomCategory(name: "Kids")
        context.insert(kids)
        let catalog = CategoryCatalog(custom: [kids])
        catalog.setSymbol("gift", forKey: kids.key)
        #expect(kids.symbol == "gift")
        #expect(catalog.option(for: kids.key).symbol == "gift")
    }

    @Test func iconChoicesOfferEveryBuiltInDefault() {
        for category in ItemCategory.allCases {
            #expect(CategoryCatalog.iconChoices.contains(category.defaultSymbol))
        }
        #expect(CategoryCatalog.iconChoices.contains(CustomCategory.defaultSymbol))
        #expect(Set(CategoryCatalog.iconChoices).count == CategoryCatalog.iconChoices.count)
    }

    // MARK: Presets

    private func presets() throws -> [SavedTripType] {
        try context.fetch(FetchDescriptor<SavedTripType>(predicate: #Predicate { $0.presetKey != nil },
                                                         sortBy: [SortDescriptor(\.createdAt)]))
    }

    @Test func presetsAreSeededOnceInTemplateOrder() throws {
        SavedTripType.seedPresetsIfNeeded(in: context)
        SavedTripType.seedPresetsIfNeeded(in: context)
        let seeded = try presets()
        #expect(seeded.map(\.name) == ["Weekend", "Beach", "Business", "Camping"])
        #expect(seeded.first?.items.count == TripTemplate.weekend.items.count)
    }

    @Test func presetsDontCountTowardTheFreeLimit() throws {
        SavedTripType.seedPresetsIfNeeded(in: context)
        let own = try context.fetchCount(FetchDescriptor<SavedTripType>(predicate: #Predicate { $0.presetKey == nil }))
        #expect(own == 0)
        #expect(SavedTripType.canSaveAnother(existingCount: own, isPro: false))
    }

    @Test func editedPresetCanBeReset() throws {
        SavedTripType.seedPresetsIfNeeded(in: context)
        let beach = try #require(try presets().first { $0.presetKey == "beach" })
        beach.name = "Island"
        beach.notes = "Reef week"
        beach.addItem("Snorkel", categoryKey: "other", quantity: 2)
        #expect(beach.items.count == TripTemplate.beach.items.count + 1)

        beach.resetToDefaults()
        try context.save()
        #expect(beach.name == "Beach")
        #expect(beach.notes.isEmpty)
        #expect(beach.orderedItems.map(\.name) == TripTemplate.beach.items.map(\.0))
        #expect(try context.fetchCount(FetchDescriptor<SavedTripTypeItem>(predicate: #Predicate { $0.name == "Snorkel" })) == 0)
    }

    @Test func missingPresetIsRestoredWithoutDuplicatingOthers() throws {
        SavedTripType.seedPresetsIfNeeded(in: context)
        let camping = try #require(try presets().first { $0.presetKey == "camping" })
        context.delete(camping)
        try context.save()

        SavedTripType.seedPresetsIfNeeded(in: context)
        #expect(try presets().count == TripTemplate.allCases.count)
    }

    @Test func listsStartWithoutADescription() throws {
        SavedTripType.seedPresetsIfNeeded(in: context)
        #expect(try presets().allSatisfy { $0.notes.isEmpty })

        let trip = Trip(name: "Trip")
        context.insert(trip)
        #expect(SavedTripType.make(from: trip, name: "Mine").notes.isEmpty)
    }
}
