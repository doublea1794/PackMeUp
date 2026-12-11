import Foundation

/// How a trip gets to where it's going. Only flying shows the airline bag check.
enum TravelMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case air, land, sea

    var id: String { rawValue }

    var title: String {
        switch self {
        case .air: "By air"
        case .land: "By land"
        case .sea: "By sea"
        }
    }

    var symbol: String {
        switch self {
        case .air: "airplane"
        case .land: "car.fill"
        case .sea: "ferry.fill"
        }
    }
}

extension Trip {
    var travelMode: TravelMode? {
        get { travelModeRaw.flatMap(TravelMode.init(rawValue:)) }
        set { travelModeRaw = newValue?.rawValue }
    }

    /// Whether the trip shows the airline: when it flies, or when no way of getting there was
    /// picked (trips made before the choice existed keep their airline).
    var showsAirline: Bool {
        travelMode == nil || travelMode == .air
    }
}
