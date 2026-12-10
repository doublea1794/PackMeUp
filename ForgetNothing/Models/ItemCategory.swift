import Foundation
import SwiftData
import Observation

/// The built-in groups a packing item can belong to. Their raw values are the category keys
/// stored on items (`categoryRaw`); the user's own categories use `CustomCategory.key`.
enum ItemCategory: String, CaseIterable, Identifiable, Codable {
    case clothes, toiletries, tech, documents, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clothes: "Clothes"
        case .toiletries: "Toiletries"
        case .tech: "Tech"
        case .documents: "Documents"
        case .other: "Other"
        }
    }

    /// The icon the app ships with.
    var defaultSymbol: String {
        switch self {
        case .clothes: "tshirt"
        case .toiletries: "drop"
        case .tech: "bolt"
        case .documents: "doc.text"
        case .other: "shippingbox"
        }
    }

    /// The icon shown: the one the user picked, or the default.
    var symbol: String { BuiltInCategoryIcons.shared.symbol(for: self) }

    var option: CategoryOption {
        CategoryOption(key: rawValue, title: title, symbol: symbol, isCustom: false)
    }
}

/// Icons the user picked for the built-in categories, kept on this device. (A custom category keeps
/// its own in `CustomCategory.symbol`.) Observable, so screens showing a category redraw on a change.
@Observable
final class BuiltInCategoryIcons {
    static let shared = BuiltInCategoryIcons()

    private static let storageKey = "builtInCategoryIcons"
    @ObservationIgnored private let defaults: UserDefaults
    /// Category key → symbol, for categories whose icon was changed.
    private var picked: [String: String]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        picked = defaults.dictionary(forKey: Self.storageKey) as? [String: String] ?? [:]
    }

    func symbol(for category: ItemCategory) -> String {
        picked[category.rawValue] ?? category.defaultSymbol
    }

    func set(_ symbol: String, for category: ItemCategory) {
        picked[category.rawValue] = symbol == category.defaultSymbol ? nil : symbol
        defaults.set(picked, forKey: Self.storageKey)
    }
}

/// A category the user made. Items point at it by `key`, so renaming it renames it everywhere.
@Model
final class CustomCategory {
    var uuid: UUID = UUID()
    var name: String
    var symbol: String = "tag"
    var createdAt: Date = Date()

    init(name: String, symbol: String = "tag") {
        self.name = name
        self.symbol = symbol
    }

    var key: String { "custom:\(uuid.uuidString)" }

    var option: CategoryOption {
        CategoryOption(key: key, title: name, symbol: symbol, isCustom: true)
    }

    /// The icon a new category starts with.
    static let defaultSymbol = "tag"

    /// Deletes the category and moves everything filed under it to Other.
    static func delete(_ category: CustomCategory, in context: ModelContext) {
        let key = category.key
        let other = ItemCategory.other.rawValue
        for item in (try? context.fetch(FetchDescriptor<PackingItem>(predicate: #Predicate { $0.categoryRaw == key }))) ?? [] {
            item.categoryRaw = other
        }
        for item in (try? context.fetch(FetchDescriptor<EssentialItem>(predicate: #Predicate { $0.categoryRaw == key }))) ?? [] {
            item.categoryRaw = other
        }
        for item in (try? context.fetch(FetchDescriptor<SavedTripTypeItem>(predicate: #Predicate { $0.categoryRaw == key }))) ?? [] {
            item.categoryRaw = other
        }
        context.delete(category)
    }
}

/// A category as the UI shows it, whether built-in or custom.
struct CategoryOption: Identifiable, Hashable {
    let key: String
    let title: String
    let symbol: String
    let isCustom: Bool

    var id: String { key }
}

/// Every category in display order, and the lookup from an item's stored key to what to show.
struct CategoryCatalog {
    let custom: [CustomCategory]

    /// Icons to pick from for any category, built-in defaults first. Six to a row.
    static let iconChoices = [
        "tshirt", "drop", "bolt", "doc.text", "shippingbox", "tag",
        "heart", "star", "camera", "gamecontroller", "book", "fork.knife",
        "cup.and.saucer", "pawprint", "figure.walk", "dumbbell", "bicycle", "snowflake",
        "beach.umbrella", "cross.case", "pills", "gift", "bag", "briefcase",
        "airplane", "car", "sun.max", "leaf", "headphones", "creditcard",
    ]

    /// Changes the icon of the category stored under `key`, built-in or custom.
    func setSymbol(_ symbol: String, forKey key: String) {
        if let builtIn = ItemCategory(rawValue: key) {
            BuiltInCategoryIcons.shared.set(symbol, for: builtIn)
        } else if let category = custom.first(where: { $0.key == key }) {
            category.symbol = symbol
        }
    }

    /// Built-ins first, then the user's categories, with Other last as the catch-all.
    var all: [CategoryOption] {
        ItemCategory.allCases.filter { $0 != .other }.map(\.option)
            + custom.sorted { $0.createdAt < $1.createdAt }.map(\.option)
            + [ItemCategory.other.option]
    }

    /// The key an item is grouped under: its own if the category still exists, otherwise Other.
    func resolvedKey(_ key: String) -> String {
        if ItemCategory(rawValue: key) != nil || custom.contains(where: { $0.key == key }) { return key }
        return ItemCategory.other.rawValue
    }

    func option(for key: String) -> CategoryOption {
        let resolved = resolvedKey(key)
        return all.first { $0.key == resolved } ?? ItemCategory.other.option
    }

    /// Categories that have at least one of the given items, in display order.
    func used<Item: PackableItem>(by items: [Item]) -> [CategoryOption] {
        let keys = Set(items.map { resolvedKey($0.categoryRaw) })
        return all.filter { keys.contains($0.key) }
    }

    func items<Item: PackableItem>(_ items: [Item], in key: String) -> [Item] {
        items.filter { resolvedKey($0.categoryRaw) == key }
    }

    /// Whether `name` is already taken by a built-in or another custom category.
    func isNameTaken(_ name: String, excluding category: CustomCategory? = nil) -> Bool {
        let wanted = name.trimmingCharacters(in: .whitespaces).lowercased()
        if ItemCategory.allCases.contains(where: { $0.title.lowercased() == wanted }) { return true }
        return custom.contains { $0 !== category && $0.name.lowercased() == wanted }
    }
}

/// What every kind of list item has in common, so one edit sheet and one row style serve them all.
protocol PackableItem: AnyObject, Identifiable {
    var name: String { get set }
    var categoryRaw: String { get set }
    var quantity: Int { get set }
}

/// The values collected by the add-item sheet.
struct NewItem {
    var name: String
    var categoryKey: String
    var quantity: Int
}
