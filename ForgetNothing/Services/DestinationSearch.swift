import Foundation
import MapKit
import Observation

/// Live place search for picking a trip destination, using Apple Maps search.
///
/// Needs no location permission: the app never asks where the user is.
@MainActor
@Observable
final class DestinationSearch: NSObject, MKLocalSearchCompleterDelegate {
    private(set) var results: [MKLocalSearchCompletion] = []

    @ObservationIgnored private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        // Cities, regions and countries, plus places people travel to (not shops or restaurants).
        completer.resultTypes = [.address, .pointOfInterest]
        completer.pointOfInterestFilter = MKPointOfInterestFilter(including: Self.travelCategories)
    }

    /// Kinds of places a trip can be headed for.
    static var travelCategories: [MKPointOfInterestCategory] {
        var categories: [MKPointOfInterestCategory] = [
            .nationalPark, .park, .beach, .campground, .airport, .amusementPark, .hotel, .marina,
            .stadium, .university,
        ]
        if #available(iOS 18, *) {
            categories += [.skiing, .hiking, .rvPark, .nationalMonument, .landmark, .castle, .conventionCenter]
        }
        return categories
    }

    /// Call on every change to the search text; the completer throttles requests itself.
    func search(for text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            completer.cancel()
            results = []
        } else {
            completer.queryFragment = trimmed
        }
    }

    /// Looks up a search result's coordinates, country and time zone.
    func place(for completion: MKLocalSearchCompletion) async throws -> DestinationPlace {
        let request = MKLocalSearch.Request(completion: completion)
        let response = try await MKLocalSearch(request: request).start()
        guard let item = response.mapItems.first else { throw URLError(.resourceUnavailable) }
        return DestinationPlace(name: completion.title, subtitle: completion.subtitle, mapItem: item)
    }

    // MARK: MKLocalSearchCompleterDelegate (called on the main thread)

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let latest = completer.results
        MainActor.assumeIsolated { results = latest }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        MainActor.assumeIsolated { results = [] }
    }
}

extension DestinationPlace {
    init(name: String, subtitle: String, mapItem: MKMapItem) {
        let coordinate: CLLocationCoordinate2D
        let country: String?
        if #available(iOS 26, *) {
            coordinate = mapItem.location.coordinate
            country = mapItem.addressRepresentations?.region?.identifier
        } else {
            coordinate = mapItem.placemark.coordinate
            country = mapItem.placemark.isoCountryCode
        }
        self.init(name: name, subtitle: subtitle,
                  latitude: coordinate.latitude, longitude: coordinate.longitude,
                  countryCode: country?.uppercased(), timeZoneIdentifier: mapItem.timeZone?.identifier)
    }
}
