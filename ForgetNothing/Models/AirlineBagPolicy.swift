import Foundation

/// An airline the app lists, from the bundled directory (`server/data/airlines.json`, shared with
/// the server). Any of them can be picked; its policy comes from `BagPolicyStore`.
struct Airline: Identifiable, Hashable, Codable, Sendable {
    /// IATA code, stored on the trip.
    let code: String
    let name: String

    var id: String { code }

    /// Every listed airline, alphabetical.
    static let directory: [Airline] = {
        guard let url = Bundle.main.url(forResource: "airlines", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let airlines = try? JSONDecoder().decode([Airline].self, from: data)
        else { return AirlineBagPolicy.bundled.map { Airline(code: $0.code, name: $0.name) } }
        return airlines
    }()

    static func named(_ code: String) -> Airline? {
        directory.first { $0.code == code }
    }
}

/// What an airline includes in the fare, per kind of bag, for the Pro bag check.
///
/// Live policies come from the server, which reads each airline's own baggage page with AI once a
/// week (server/README.md). `bundled` is the offline fallback for the most-flown airlines, used
/// until the server has answered. Only counts, never fees: fees change often, so the check says a
/// bag will cost extra and links to the airline's page.
struct AirlineBagPolicy: Identifiable, Hashable, Codable, Sendable {
    let code: String
    let name: String
    /// The fare the counts are for, shown with the check ("Main Cabin, US domestic").
    let fare: String
    let includedPersonalItems: Int
    let includedCarryOns: Int
    let includedCheckedBags: Int
    /// The airline's own baggage page, where the counts were read.
    let url: URL
    /// When the server last read that page. Nil for the bundled fallback.
    var checkedAt: Date?

    var id: String { code }

    enum CodingKeys: String, CodingKey {
        case code, name, fare, includedPersonalItems, includedCarryOns, includedCheckedBags, checkedAt
        case url = "sourceUrl"
    }

    /// How many of a kind come with the fare. Backpacks count as personal items, small suitcases as
    /// carry-ons and large suitcases as checked bags. Other bags are always extra.
    func included(_ kind: BagKind) -> Int {
        switch kind {
        case .personalItem: includedPersonalItems
        case .carryOn: includedCarryOns
        case .checked: includedCheckedBags
        case .oversize: 0
        }
    }

    static func bundled(_ code: String) -> AirlineBagPolicy? {
        bundled.first { $0.code == code }
    }

    /// Offline fallback, alphabetical. Reviewed by hand in December 2026; the server's weekly
    /// check replaces these as soon as the app has fetched once.
    static let bundled: [AirlineBagPolicy] = [
        .init(code: "AS", name: "Alaska Airlines", fare: "Main, US domestic",
              includedPersonalItems: 1, includedCarryOns: 1, includedCheckedBags: 0,
              url: URL(string: "https://www.alaskaair.com/content/travel-info/baggage/overview")!),
        .init(code: "AA", name: "American Airlines", fare: "Main Cabin, US domestic",
              includedPersonalItems: 1, includedCarryOns: 1, includedCheckedBags: 0,
              url: URL(string: "https://www.aa.com/i18n/travel-info/baggage/baggage.jsp")!),
        .init(code: "DL", name: "Delta", fare: "Main Cabin, US domestic",
              includedPersonalItems: 1, includedCarryOns: 1, includedCheckedBags: 0,
              url: URL(string: "https://www.delta.com/us/en/baggage/overview")!),
        .init(code: "F9", name: "Frontier", fare: "Basic fare",
              includedPersonalItems: 1, includedCarryOns: 0, includedCheckedBags: 0,
              url: URL(string: "https://www.flyfrontier.com/travel/travel-info/bag-options/")!),
        .init(code: "B6", name: "JetBlue", fare: "Blue, US domestic",
              includedPersonalItems: 1, includedCarryOns: 1, includedCheckedBags: 0,
              url: URL(string: "https://www.jetblue.com/help/baggage")!),
        .init(code: "WN", name: "Southwest", fare: "Basic and Choice fares",
              includedPersonalItems: 1, includedCarryOns: 1, includedCheckedBags: 0,
              url: URL(string: "https://www.southwest.com/help/baggage")!),
        .init(code: "NK", name: "Spirit", fare: "Basic fare",
              includedPersonalItems: 1, includedCarryOns: 0, includedCheckedBags: 0,
              url: URL(string: "https://www.spirit.com/help-center")!),
        .init(code: "UA", name: "United", fare: "Economy, US domestic",
              includedPersonalItems: 1, includedCarryOns: 1, includedCheckedBags: 0,
              url: URL(string: "https://www.united.com/en/us/fly/baggage.html")!),
    ]
}

/// Whether a trip's bags fit what its airline includes, kind by kind.
struct BagCheck: Equatable, Sendable {
    struct Line: Equatable, Identifiable, Sendable {
        let kind: BagKind
        let bringing: Int
        let included: Int

        var id: BagKind { kind }
        /// Bags of this kind beyond what the fare includes.
        var extra: Int { max(0, bringing - included) }

        /// "Included", or what the extra bags mean.
        var verdict: String {
            guard extra > 0 else { return "Included" }
            switch kind {
            case .personalItem:
                return included == 0 ? "Not included" : "Only \(included) allowed: pack the rest into another bag"
            case .carryOn:
                return included == 0 ? "Not included: expect a fee" : "Only \(included) included: expect a fee for \(extra)"
            case .checked:
                return included == 0 ? "Expect a fee" : "\(included) included: expect a fee for \(extra)"
            case .oversize:
                return "Expect a fee"
            }
        }
    }

    let lines: [Line]

    init(plan: BagPlan, policy: AirlineBagPolicy) {
        lines = BagKind.allCases.filter { plan[$0] > 0 }.map {
            Line(kind: $0, bringing: plan[$0], included: policy.included($0))
        }
    }

    /// Bags that will likely cost something (an extra backpack has to go in another bag, so it doesn't count).
    var paidBags: Int {
        lines.filter { $0.kind != .personalItem }.reduce(0) { $0 + $1.extra }
    }

    var isAllIncluded: Bool { lines.allSatisfy { $0.extra == 0 } }

    /// "Your bags are included", "You'll likely pay for 2 bags".
    var headline: String {
        if isAllIncluded { return "Your bags are included" }
        if paidBags == 0 { return "Too many backpacks" }
        return paidBags == 1 ? "You'll likely pay for 1 bag" : "You'll likely pay for \(paidBags) bags"
    }
}
