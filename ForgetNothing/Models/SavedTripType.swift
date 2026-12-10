import Foundation
import SwiftData

/// A reusable packing list offered as a starting point for new trips.
///
/// Two kinds share this model:
/// - Presets (`presetKey` set): the built-in Weekend, Beach, Business and Camping lists, seeded from
///   `TripTemplate` so users can edit them. Everyone has all four; they can be reset but not deleted.
/// - Trip types the user saved from one of their trips (`presetKey` nil). Free users can keep one;
///   Forget Nothing Pro removes the limit.
@Model
final class SavedTripType {
    var name: String
    var createdAt: Date = Date()
    /// The `TripTemplate` raw value this list was seeded from, or nil for a user's own trip type.
    var presetKey: String?
    /// An optional description the user writes under the list's name. Empty until they add one.
    var notes: String = ""

    @Relationship(deleteRule: .cascade, inverse: \SavedTripTypeItem.tripType)
    var items: [SavedTripTypeItem] = []

    init(name: String) {
        self.name = name
    }

    /// How many saved trip types a free user can have. Presets don't count.
    static let freeLimit = 1

    /// Whether the user may save another trip type: Pro users always can, free users up to `freeLimit`.
    static func canSaveAnother(existingCount: Int, isPro: Bool) -> Bool {
        isPro || existingCount < freeLimit
    }

    var preset: TripTemplate? { presetKey.flatMap(TripTemplate.init(rawValue:)) }
    var isPreset: Bool { presetKey != nil }

    var symbol: String { preset?.symbol ?? "square.stack" }

    /// What a new trip started from this list is called by default.
    var defaultTripName: String { isPreset ? "\(name) trip" : name }

    /// Items in the order they were saved.
    var orderedItems: [SavedTripTypeItem] {
        items.sorted { $0.order < $1.order }
    }

    func addItem(_ name: String, categoryKey: String, quantity: Int = 1) {
        let next = (items.map(\.order).max() ?? -1) + 1
        items.append(SavedTripTypeItem(name: name, categoryKey: categoryKey, quantity: quantity, order: next))
    }

    /// Copies a trip's items (names, categories and quantities, not packed state) into a new saved type.
    static func make(from trip: Trip, name: String) -> SavedTripType {
        let type = SavedTripType(name: name)
        let sorted = trip.items.sorted { $0.createdAt < $1.createdAt }
        type.items = sorted.enumerated().map { offset, item in
            SavedTripTypeItem(name: item.name, categoryKey: item.categoryRaw, quantity: item.quantity, order: offset)
        }
        return type
    }

    // MARK: Presets

    /// Makes an editable copy of a built-in template.
    static func makePreset(_ template: TripTemplate) -> SavedTripType {
        let type = SavedTripType(name: template.title)
        type.presetKey = template.rawValue
        type.fillWithDefaults(of: template)
        return type
    }

    /// Puts a preset back to the built-in name and items, with no description.
    func resetToDefaults() {
        guard let preset else { return }
        name = preset.title
        notes = ""
        let old = items
        items = []
        old.forEach { $0.modelContext?.delete($0) }
        fillWithDefaults(of: preset)
    }

    private func fillWithDefaults(of template: TripTemplate) {
        items = template.items.enumerated().map { offset, entry in
            SavedTripTypeItem(name: entry.0, categoryKey: entry.1.rawValue, order: offset)
        }
    }

    /// Adds any built-in preset that isn't stored yet (on first launch, or after a new one ships).
    static func seedPresetsIfNeeded(in context: ModelContext) {
        let stored = (try? context.fetch(FetchDescriptor<SavedTripType>(predicate: #Predicate { $0.presetKey != nil }))) ?? []
        let existing = Set(stored.compactMap(\.presetKey))
        for (offset, template) in TripTemplate.allCases.enumerated() where !existing.contains(template.rawValue) {
            let preset = makePreset(template)
            preset.createdAt = Date(timeIntervalSince1970: Double(offset)) // keeps presets in template order
            context.insert(preset)
        }
    }
}

@Model
final class SavedTripTypeItem: PackableItem {
    var name: String
    var categoryRaw: String
    var quantity: Int = 1
    var order: Int = 0
    var tripType: SavedTripType?

    init(name: String, categoryKey: String, quantity: Int = 1, order: Int) {
        self.name = name
        self.categoryRaw = categoryKey
        self.quantity = quantity
        self.order = order
    }
}
