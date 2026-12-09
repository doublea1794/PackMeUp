import Foundation

/// The original contents of the preset lists. Copied into `SavedTripType` on first launch so users can
/// edit them, and used again when a preset is reset.
enum TripTemplate: String, CaseIterable, Identifiable {
    case weekend, beach, business, camping

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weekend: "Weekend"
        case .beach: "Beach"
        case .business: "Business"
        case .camping: "Camping"
        }
    }

    var symbol: String {
        switch self {
        case .weekend: "bag"
        case .beach: "sun.max"
        case .business: "briefcase"
        case .camping: "tent"
        }
    }

    var items: [(String, ItemCategory)] {
        switch self {
        case .weekend:
            [("T-shirts", .clothes), ("Pants", .clothes), ("Underwear", .clothes), ("Socks", .clothes), ("Pajamas", .clothes),
             ("Toothbrush", .toiletries), ("Toothpaste", .toiletries), ("Deodorant", .toiletries),
             ("Phone charger", .tech), ("Headphones", .tech),
             ("ID", .documents), ("Wallet", .documents)]
        case .beach:
            [("Swimsuit", .clothes), ("Cover-up", .clothes), ("Sandals", .clothes), ("Sun hat", .clothes), ("Sunglasses", .clothes),
             ("Sunscreen", .toiletries), ("After-sun lotion", .toiletries), ("Toothbrush", .toiletries),
             ("Phone charger", .tech), ("Waterproof phone case", .tech),
             ("ID", .documents), ("Booking confirmation", .documents),
             ("Beach towel", .other), ("Book", .other), ("Water bottle", .other)]
        case .business:
            [("Suit", .clothes), ("Dress shirts", .clothes), ("Dress shoes", .clothes), ("Belt", .clothes), ("Casual outfit", .clothes),
             ("Toothbrush", .toiletries), ("Razor", .toiletries), ("Deodorant", .toiletries),
             ("Laptop", .tech), ("Laptop charger", .tech), ("Phone charger", .tech), ("Display adapter", .tech),
             ("Passport or ID", .documents), ("Itinerary", .documents), ("Business cards", .documents)]
        case .camping:
            [("Hiking boots", .clothes), ("Rain jacket", .clothes), ("Warm layers", .clothes), ("Wool socks", .clothes),
             ("Toothbrush", .toiletries), ("Biodegradable soap", .toiletries), ("Bug spray", .toiletries), ("Sunscreen", .toiletries),
             ("Headlamp", .tech), ("Power bank", .tech),
             ("Permits", .documents), ("Map", .documents),
             ("Tent", .other), ("Sleeping bag", .other), ("Sleeping pad", .other), ("Camp stove", .other),
             ("Water bottle", .other), ("First aid kit", .other)]
        }
    }
}
