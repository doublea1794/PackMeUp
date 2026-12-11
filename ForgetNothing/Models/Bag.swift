import Foundation

/// The kinds of bag a trip can bring. Raw values are stored on trips, so they keep their
/// original airline names even though the app now calls them by what they are.
enum BagKind: String, CaseIterable, Identifiable, Codable, Sendable {
    case personalItem, carryOn, checked, oversize

    var id: String { rawValue }

    var title: String {
        switch self {
        case .personalItem: "Backpack"
        case .carryOn: "Small suitcase"
        case .checked: "Large suitcase"
        case .oversize: "Other"
        }
    }

    /// "2 small suitcases", "1 backpack".
    func countText(_ count: Int) -> String {
        let noun: String = switch self {
        case .personalItem: count == 1 ? "backpack" : "backpacks"
        case .carryOn: count == 1 ? "small suitcase" : "small suitcases"
        case .checked: count == 1 ? "large suitcase" : "large suitcases"
        case .oversize: count == 1 ? "other bag" : "other bags"
        }
        return "\(count) \(noun)"
    }

    var symbol: String {
        switch self {
        case .personalItem: "backpack"
        case .carryOn: "suitcase.rolling"
        case .checked: "suitcase.cart"
        case .oversize: "shippingbox"
        }
    }
}

/// A bag the user named themselves, such as golf clubs or a stroller.
struct CustomBag: Identifiable, Equatable, Codable, Sendable {
    var id = UUID()
    var name: String
    var count = 1

    static let symbol = "tag"

    /// "Golf clubs", or "Stroller ×2".
    var summaryText: String { count == 1 ? name : "\(name) ×\(count)" }
}

/// How many of each kind of bag a trip brings, plus any bags the user named.
struct BagPlan: Equatable, Sendable {
    var personalItem = 0
    var carryOn = 0
    var checked = 0
    var oversize = 0
    var custom: [CustomBag] = []

    static let maxPerKind = 9
    static let maxNameLength = 40
    /// What turning bags on starts with: one small suitcase.
    static let starter = BagPlan(carryOn: 1)

    subscript(kind: BagKind) -> Int {
        get {
            switch kind {
            case .personalItem: personalItem
            case .carryOn: carryOn
            case .checked: checked
            case .oversize: oversize
            }
        }
        set {
            let clamped = min(max(newValue, 0), Self.maxPerKind)
            switch kind {
            case .personalItem: personalItem = clamped
            case .carryOn: carryOn = clamped
            case .checked: checked = clamped
            case .oversize: oversize = clamped
            }
        }
    }

    var total: Int {
        BagKind.allCases.reduce(0) { $0 + self[$1] } + custom.reduce(0) { $0 + $1.count }
    }
    var isEmpty: Bool { total == 0 }

    /// Adds a named bag. Blank names are ignored; the name is trimmed and capped.
    mutating func addCustom(named name: String) {
        let trimmed = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxNameLength))
        guard !trimmed.isEmpty else { return }
        custom.append(CustomBag(name: trimmed))
    }

    /// Named bags with a count of zero are dropped, as when saving.
    var withoutEmptyCustomBags: BagPlan {
        var plan = self
        plan.custom.removeAll { $0.count <= 0 }
        return plan
    }

    /// "1 backpack · 2 small suitcases · Golf clubs", or nil for no bags.
    var summary: String? { summary(keepingPartsTogether: false) }

    /// The summary, optionally with each part's spaces non-breaking so a line wraps only between
    /// bags, never inside "1 large suitcase".
    func summary(keepingPartsTogether: Bool) -> String? {
        let texts = BagKind.allCases.filter { self[$0] > 0 }.map { $0.countText(self[$0]) }
            + custom.filter { $0.count > 0 }.map(\.summaryText)
        let parts = texts.map { keepingPartsTogether ? $0.replacingOccurrences(of: " ", with: "\u{00A0}") : $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

// MARK: - Trips and bags

extension Trip {
    /// The trip's bags. Setting an empty plan turns bags off.
    var bagPlan: BagPlan {
        get {
            BagPlan(personalItem: personalItemCount, carryOn: carryOnCount,
                    checked: checkedBagCount, oversize: oversizeBagCount, custom: customBags)
        }
        set {
            personalItemCount = newValue.personalItem
            carryOnCount = newValue.carryOn
            checkedBagCount = newValue.checked
            oversizeBagCount = newValue.oversize
            customBags = newValue.custom
            if newValue.isEmpty { bringsBags = false }
        }
    }

    /// The bags the user named, stored as JSON on the trip.
    var customBags: [CustomBag] {
        get {
            guard let customBagsData else { return [] }
            return (try? JSONDecoder().decode([CustomBag].self, from: customBagsData)) ?? []
        }
        set {
            customBagsData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue)
        }
    }

    /// The airline the trip flies (Pro). Its policy comes from `BagPolicyStore`.
    var airline: Airline? {
        get { airlineCode.flatMap(Airline.named) }
        set { airlineCode = newValue?.code }
    }

    /// Takes another trip's bags, airline and way of getting there, as duplicating a trip does.
    func copyBags(from other: Trip) {
        bringsBags = other.bringsBags
        bagPlan = other.bagPlan
        airlineCode = other.airlineCode
        travelMode = other.travelMode
    }
}
