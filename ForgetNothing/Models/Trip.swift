import Foundation
import SwiftData

@Model
final class Trip {
    var uuid: UUID = UUID()
    var name: String
    /// Start date (or the only date for a one-day trip).
    var date: Date?
    /// Optional last day, for multi-day trips.
    var endDate: Date?
    /// When to send the "time to pack" reminder. `nil` means no reminder.
    var packBy: Date?
    var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \PackingItem.trip)
    var items: [PackingItem] = []

    /// Where the trip goes, in any order; use `orderedDestinations` (TripDestination.swift).
    @Relationship(deleteRule: .cascade, inverse: \TripDestination.trip)
    var destinations: [TripDestination] = []

    /// Whether the trip plans its bags (the Bags switch in New trip). Counts live in `bagPlan` (Bag.swift).
    var bringsBags: Bool = false
    var personalItemCount: Int = 0
    var carryOnCount: Int = 0
    var checkedBagCount: Int = 0
    var oversizeBagCount: Int = 0
    /// IATA code of the airline, for the Pro bag check (AirlineBagPolicy.swift).
    var airlineCode: String?
    /// Bags the user named (golf clubs, a stroller), as JSON. Use `customBags` or `bagPlan` (Bag.swift).
    var customBagsData: Data?
    /// How the trip gets there: a `TravelMode` raw value, or nil when it wasn't picked.
    var travelModeRaw: String?

    init(name: String, date: Date? = nil) {
        self.name = name
        self.date = date
    }

    var packedCount: Int { items.filter(\.isPacked).count }

    var progress: Double {
        items.isEmpty ? 0 : Double(packedCount) / Double(items.count)
    }

    var isFullyPacked: Bool { !items.isEmpty && packedCount == items.count }

    /// Items in one category: unpacked first (oldest first), then packed.
    func items(in categoryKey: String, catalog: CategoryCatalog) -> [PackingItem] {
        catalog.items(items, in: categoryKey).sorted(by: PackingItem.checklistOrder)
    }

    @discardableResult
    func addItem(_ name: String, categoryKey: String, quantity: Int = 1) -> PackingItem {
        let item = PackingItem(name: name, categoryKey: categoryKey, quantity: max(1, quantity))
        items.append(item)
        return item
    }

    @discardableResult
    func addItem(_ name: String, category: ItemCategory, quantity: Int = 1) -> PackingItem {
        addItem(name, categoryKey: category.rawValue, quantity: quantity)
    }

    /// Copies another list's items in order (names, categories and quantities; everything unpacked).
    func addItems<Item: PackableItem>(from source: [Item]) {
        for item in source { addItem(item.name, categoryKey: item.categoryRaw, quantity: item.quantity) }
    }

    /// Copies another trip's items in their order (everything unpacked).
    func addItems(copyingFrom other: Trip) {
        for item in other.items.sorted(by: { $0.createdAt < $1.createdAt }) {
            addItem(item.name, categoryKey: item.categoryRaw, quantity: item.quantity)
        }
    }

    func uncheckAll() {
        items.forEach { $0.isPacked = false }
    }

    /// Adds each essential not already on the list (matched by name). Returns how many were added.
    @discardableResult
    func addEssentials(_ essentials: [EssentialItem]) -> Int {
        var existing = Set(items.map { $0.name.lowercased() })
        var added = 0
        for essential in essentials.sorted(by: { $0.createdAt < $1.createdAt })
        where !existing.contains(essential.name.lowercased()) {
            addItem(essential.name, categoryKey: essential.categoryRaw, quantity: essential.quantity)
            existing.insert(essential.name.lowercased())
            added += 1
        }
        return added
    }

    // MARK: Dates

    /// The last day if set and after the start, otherwise nil.
    private var validEndDate: Date? {
        guard let start = date, let end = endDate,
              !Calendar.current.isDate(end, inSameDayAs: start), end > start else { return nil }
        return end
    }

    /// Number of days the trip covers, counting both ends.
    var dayCount: Int {
        guard let start = date, let end = validEndDate else { return 1 }
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: start),
                                                   to: Calendar.current.startOfDay(for: end)).day ?? 0
        return days + 1
    }

    /// "Fri, Nov 27" or "Fri, Nov 27 – Mon, Nov 30".
    var shortDateText: String? {
        guard let start = date else { return nil }
        let style = Date.FormatStyle.dateTime.weekday(.abbreviated).month(.abbreviated).day()
        guard let end = validEndDate else { return start.formatted(style) }
        return "\(start.formatted(style)) – \(end.formatted(style))"
    }

    /// "Friday, November 27, 2026" or "Nov 27 – Nov 30, 2026 · 4 days".
    var longDateText: String? {
        guard let start = date else { return nil }
        guard let end = validEndDate else {
            return start.formatted(.dateTime.weekday(.wide).month(.wide).day().year())
        }
        let from = start.formatted(.dateTime.month(.abbreviated).day())
        let to = end.formatted(.dateTime.month(.abbreviated).day().year())
        return "\(from) – \(to) · \(dayCount) days"
    }
}

@Model
final class PackingItem: PackableItem {
    var name: String
    var categoryRaw: String
    var quantity: Int = 1
    var isPacked: Bool = false
    var createdAt: Date = Date()
    var trip: Trip?

    init(name: String, categoryKey: String, quantity: Int = 1) {
        self.name = name
        self.categoryRaw = categoryKey
        self.quantity = quantity
    }

    /// Checklist order within a group: unpacked first, then oldest first.
    static func checklistOrder(_ a: PackingItem, _ b: PackingItem) -> Bool {
        if a.isPacked != b.isPacked { return !a.isPacked }
        return a.createdAt < b.createdAt
    }
}
