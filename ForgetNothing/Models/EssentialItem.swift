import Foundation
import SwiftData

/// Something the user always packs (phone charger, wallet...). Offered when a trip is created.
@Model
final class EssentialItem: PackableItem {
    var name: String
    var categoryRaw: String
    var quantity: Int = 1
    var createdAt: Date = Date()

    init(name: String, categoryKey: String, quantity: Int = 1) {
        self.name = name
        self.categoryRaw = categoryKey
        self.quantity = quantity
    }

    convenience init(name: String, category: ItemCategory) {
        self.init(name: name, categoryKey: category.rawValue)
    }

    /// Starter list so the feature is useful on first launch. Users can edit or delete these.
    static let starterItems: [(String, ItemCategory)] = [
        ("Phone charger", .tech),
        ("Wallet", .documents),
        ("ID", .documents),
        ("Keys", .other),
        ("Toothbrush", .toiletries),
        ("Medications", .toiletries),
    ]

    /// Inserts the starter list once, on the first launch that has this feature.
    static func seedIfNeeded(in context: ModelContext) {
        let key = "essentialsSeeded"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        for (offset, entry) in starterItems.enumerated() {
            let item = EssentialItem(name: entry.0, category: entry.1)
            item.createdAt = Date().addingTimeInterval(Double(offset)) // keep starter order stable
            context.insert(item)
        }
        UserDefaults.standard.set(true, forKey: key)
    }
}
