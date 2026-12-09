import Foundation
import SwiftData

/// A packing list the user saved from one of their trips, offered as a starting point for new trips.
/// Free users can keep one; Forget Nothing Pro removes the limit.
@Model
final class SavedTripType {
    var name: String
    var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \SavedTripTypeItem.tripType)
    var items: [SavedTripTypeItem] = []

    init(name: String) {
        self.name = name
    }

    /// How many saved trip types a free user can have.
    static let freeLimit = 1

    /// Whether the user may save another trip type: Pro users always can, free users up to `freeLimit`.
    static func canSaveAnother(existingCount: Int, isPro: Bool) -> Bool {
        isPro || existingCount < freeLimit
    }

    /// Items in the order they were saved.
    var orderedItems: [SavedTripTypeItem] {
        items.sorted { $0.order < $1.order }
    }

    /// Copies a trip's items (names and categories, not packed state) into a new saved type.
    static func make(from trip: Trip, name: String) -> SavedTripType {
        let type = SavedTripType(name: name)
        let sorted = trip.items.sorted { $0.createdAt < $1.createdAt }
        type.items = sorted.enumerated().map { offset, item in
            SavedTripTypeItem(name: item.name, category: item.category, order: offset)
        }
        return type
    }
}

@Model
final class SavedTripTypeItem {
    var name: String
    var categoryRaw: String
    var order: Int = 0
    var tripType: SavedTripType?

    init(name: String, category: ItemCategory, order: Int) {
        self.name = name
        self.categoryRaw = category.rawValue
        self.order = order
    }

    var category: ItemCategory {
        get { ItemCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }
}
