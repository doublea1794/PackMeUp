import Foundation
import SwiftData

/// A place a trip goes to. A trip can have several, in order (Lisbon, then Porto).
///
/// Picked from Apple Maps search, which fills in the coordinates, country and time zone that
/// weather and destination essentials need (docs/pro-tier.md, 3b). A name typed while offline
/// has none of those.
///
/// Every property has a default so CloudKit can be turned on later without reworking the model.
@Model
final class TripDestination {
    var uuid: UUID = UUID()
    /// "Lisbon", "Yosemite National Park".
    var name: String = ""
    /// The search result's second line, such as "Portugal" or "CA, United States". Can be empty.
    var subtitle: String = ""
    var latitude: Double?
    var longitude: Double?
    /// ISO 3166 country code, such as "PT".
    var countryCode: String?
    var timeZoneIdentifier: String?
    var order: Int = 0
    var trip: Trip?

    init(place: DestinationPlace, order: Int) {
        self.name = place.name
        self.subtitle = place.subtitle
        self.latitude = place.latitude
        self.longitude = place.longitude
        self.countryCode = place.countryCode
        self.timeZoneIdentifier = place.timeZoneIdentifier
        self.order = order
    }

    /// Whether search found this place on the map (needed for weather).
    var hasCoordinates: Bool { latitude != nil && longitude != nil }

    /// The place's details, for copying it onto another trip.
    var place: DestinationPlace {
        DestinationPlace(name: name, subtitle: subtitle, latitude: latitude, longitude: longitude,
                         countryCode: countryCode, timeZoneIdentifier: timeZoneIdentifier)
    }
}

/// A place from destination search, before it's saved on a trip.
struct DestinationPlace: Hashable {
    var name: String
    var subtitle: String = ""
    var latitude: Double?
    var longitude: Double?
    var countryCode: String?
    var timeZoneIdentifier: String?
}

extension Trip {
    /// Destinations in trip order.
    var orderedDestinations: [TripDestination] {
        destinations.sorted { $0.order < $1.order }
    }

    /// "Lisbon", "Lisbon and Porto", "Lisbon, Porto, and Madrid", "Lisbon, Porto, and 2 more".
    var destinationSummary: String? {
        let names = orderedDestinations.map(\.name).filter { !$0.isEmpty }
        guard !names.isEmpty else { return nil }
        let parts = names.count <= 3 ? names : Array(names.prefix(2)) + ["\(names.count - 2) more"]
        return ListFormatter.localizedString(byJoining: parts)
    }

    /// The summary for showing under the trip's name: nil when it only repeats that name,
    /// as it does for a trip named after its one destination ("Lisbon" going to Lisbon).
    var destinationSubtitle: String? {
        guard let summary = destinationSummary else { return nil }
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let repeatsName = summary.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        return repeatsName ? nil : summary
    }

    /// Adds a destination after the existing ones.
    func addDestination(_ place: DestinationPlace) {
        let next = (destinations.map(\.order).max() ?? -1) + 1
        destinations.append(TripDestination(place: place, order: next))
    }

    func removeDestination(_ destination: TripDestination) {
        destinations.removeAll { $0 == destination }
        destination.modelContext?.delete(destination)
    }

    /// Moves destinations the way a List's `onMove` describes (offsets into `orderedDestinations`).
    func moveDestinations(from source: IndexSet, to offset: Int) {
        var ordered = orderedDestinations
        let moving = source.map { ordered[$0] }
        for index in source.sorted(by: >) { ordered.remove(at: index) }
        let insertAt = offset - source.filter { $0 < offset }.count
        ordered.insert(contentsOf: moving, at: insertAt)
        for (index, destination) in ordered.enumerated() { destination.order = index }
    }

    /// Copies another trip's destinations, in order, after any this trip already has.
    func addDestinations(from other: Trip) {
        for destination in other.orderedDestinations { addDestination(destination.place) }
    }
}
