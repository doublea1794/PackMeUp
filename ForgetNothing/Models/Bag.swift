import Foundation
import SwiftData

/// One of the user's own bags: a backpack, a carry-on suitcase, a checked bag. Set up once in
/// Account; then a trip's items can be put into bags, to see what's in each one.
///
/// Every property has a default, so CloudKit sync can be turned on later.
@Model
final class Bag {
    var uuid: UUID = UUID()
    var name: String = ""
    var kindRaw: String = BagKind.carryOn.rawValue
    /// Outer size in centimeters (handles and wheels included), stored metric whatever the region.
    var lengthCm: Double?
    var widthCm: Double?
    var depthCm: Double?
    var emptyWeightGrams: Int?
    /// Position in the user's list of bags, and in a trip's bag view.
    var order: Int = 0
    var createdAt: Date = Date()

    /// Trip items in this bag, on every trip. Deleting the bag leaves them on their lists, in no bag.
    @Relationship(deleteRule: .nullify, inverse: \PackingItem.bag)
    var items: [PackingItem] = []

    init(name: String, kind: BagKind, order: Int = 0) {
        self.name = name
        self.kindRaw = kind.rawValue
        self.order = order
    }

    var kind: BagKind {
        get { BagKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    /// The bag's name, or its kind when it has none ("Carry-on").
    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? kind.title : trimmed
    }

    /// "55 × 40 × 23 cm", once all three sides are set.
    func sizeText(metric: Bool = LuggageUnits.usesMetric) -> String? {
        guard let lengthCm, let widthCm, let depthCm else { return nil }
        let sides = [lengthCm, widthCm, depthCm].map {
            LuggageUnits.number(LuggageUnits.displayLength(cm: $0, metric: metric))
        }
        return sides.joined(separator: " × ") + " " + LuggageUnits.lengthSymbol(metric: metric)
    }

    /// "2.3 kg" or "5.1 lb".
    func weightText(metric: Bool = LuggageUnits.usesMetric) -> String? {
        guard let emptyWeightGrams else { return nil }
        let value = LuggageUnits.displayWeight(grams: emptyWeightGrams, metric: metric)
        return LuggageUnits.number(value) + " " + LuggageUnits.weightSymbol(metric: metric)
    }

    /// "Carry-on · 55 × 40 × 23 cm · 2.3 kg": the kind, unless the name already says it, then
    /// whichever measurements are set. Empty for a bag named after its kind with no measurements.
    func summary(metric: Bool = LuggageUnits.usesMetric) -> String {
        let namedAfterKind = displayName.compare(kind.title, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        return [namedAfterKind ? nil : kind.title, sizeText(metric: metric), weightText(metric: metric)]
            .compactMap { $0 }
            .joined(separator: " · ")
    }
}

/// What kind of bag it is, which is what airlines care about.
enum BagKind: String, CaseIterable, Identifiable {
    case personalItem, carryOn, checked, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .personalItem: "Personal item"
        case .carryOn: "Carry-on"
        case .checked: "Checked bag"
        case .other: "Other bag"
        }
    }

    var symbol: String {
        switch self {
        case .personalItem: "backpack"
        case .carryOn: "suitcase.rolling"
        case .checked: "suitcase.cart"
        case .other: "bag"
        }
    }

    /// What it means, under its name in the kind picker.
    var detail: String {
        switch self {
        case .personalItem: "Fits under the seat: a backpack, handbag or laptop bag"
        case .carryOn: "Goes in the overhead bin"
        case .checked: "Goes in the hold"
        case .other: "Anything else, like a cooler or a tote for a road trip"
        }
    }
}

/// Bag sizes and weights are stored metric and shown in the units the region uses for luggage:
/// inches and pounds in the US, centimeters and kilograms elsewhere.
enum LuggageUnits {
    static var usesMetric: Bool { Locale.current.measurementSystem != .us }

    static func lengthSymbol(metric: Bool = usesMetric) -> String { metric ? "cm" : "in" }
    static func weightSymbol(metric: Bool = usesMetric) -> String { metric ? "kg" : "lb" }

    static func displayLength(cm: Double, metric: Bool = usesMetric) -> Double {
        metric ? cm : cm / 2.54
    }

    static func centimeters(fromDisplay value: Double, metric: Bool = usesMetric) -> Double {
        metric ? value : value * 2.54
    }

    static func displayWeight(grams: Int, metric: Bool = usesMetric) -> Double {
        metric ? Double(grams) / 1000 : Double(grams) / 453.59237
    }

    static func grams(fromDisplay value: Double, metric: Bool = usesMetric) -> Int {
        Int((metric ? value * 1000 : value * 453.59237).rounded())
    }

    /// At most one decimal place, in the user's number format ("23", "2.3").
    static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)))
    }

    /// Reads a typed number in the user's format ("2,3" in Europe). Nil when empty, unreadable or not above zero.
    static func parse(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let value = try? Double(trimmed, format: .number), value > 0 else { return nil }
        return value
    }
}

// MARK: - Trips and bags

extension Trip {
    /// The trip's items in a bag, or for nil, in no bag: unpacked first, then oldest first.
    func items(inBag bag: Bag?) -> [PackingItem] {
        items.filter { $0.bag === bag }.sorted(by: PackingItem.checklistOrder)
    }

    /// Puts items into a bag, taking them out of whichever bag they were in. Nil takes them out of any bag.
    func move(_ moving: [PackingItem], to bag: Bag?) {
        for item in moving where item.trip === self { item.bag = bag }
    }

    /// The bag's contents as plain text, for sharing (say, with an airline if the bag goes missing).
    ///
    ///     Carry-on · Lisbon weekend
    ///     • Passport
    ///     • T-shirt ×3
    func contentsText(of bag: Bag) -> String {
        let lines = items.filter { $0.bag === bag }
            .sorted { $0.createdAt < $1.createdAt }
            .map { "• \($0.name)" + ($0.quantity > 1 ? " ×\($0.quantity)" : "") }
        return (["\(bag.displayName) · \(name)"] + lines).joined(separator: "\n")
    }

    /// Copies another trip's items in their order, keeping the bag each one is in (everything unpacked).
    func addItems(copyingFrom other: Trip) {
        for item in other.items.sorted(by: { $0.createdAt < $1.createdAt }) {
            let copy = addItem(item.name, categoryKey: item.categoryRaw, quantity: item.quantity)
            copy.bag = item.bag
        }
    }
}
