import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Suggests clothes for a trip's weather. Uses Apple's on-device model when the device has Apple
/// Intelligence turned on, so nothing about the trip leaves the phone; otherwise, simple rules.
enum ClothingSuggester {
    enum Source: Equatable, Sendable {
        /// Apple Intelligence, on this device.
        case onDeviceAI
        /// `ClothingRules`.
        case rules
    }

    struct Result: Sendable {
        var suggestions: [ClothingSuggestion]
        var source: Source
    }

    static let maxSuggestions = 12

    /// - Parameter existingItems: names already on the trip, left out of the suggestions.
    static func suggest(for weather: TripWeatherSummary, travelMode: TravelMode?,
                        existingItems: [String]) async -> Result {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), !CommandLine.arguments.contains("-demoData"),
           let suggestions = await onDeviceSuggestions(for: weather, travelMode: travelMode,
                                                       existingItems: existingItems) {
            let kept = suggestions.checked(against: weather).removingItems(named: existingItems)
            if !kept.isEmpty {
                return Result(suggestions: Array(kept.prefix(maxSuggestions)), source: .onDeviceAI)
            }
        }
        #endif
        let rules = ClothingRules.suggestions(for: weather).removingItems(named: existingItems)
        return Result(suggestions: Array(rules.prefix(maxSuggestions)), source: .rules)
    }

    /// How long to wait for the on-device model before using the rules instead.
    static let aiTimeout: Duration = .seconds(15)

    #if canImport(FoundationModels)
    /// The model's answer, or nil if it's unavailable, fails or takes longer than `aiTimeout`.
    @available(iOS 26.0, *)
    private static func onDeviceSuggestions(for weather: TripWeatherSummary, travelMode: TravelMode?,
                                            existingItems: [String]) async -> [ClothingSuggestion]? {
        await withTaskGroup(of: [ClothingSuggestion]?.self) { group in
            group.addTask {
                try? await OnDeviceClothingModel.suggest(for: weather, travelMode: travelMode,
                                                         existingItems: existingItems)
            }
            group.addTask {
                try? await Task.sleep(for: aiTimeout)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }
    #endif
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
@Generable
struct GeneratedPackingList {
    @Guide(description: "Clothing and rain or sun gear to pack, most important first")
    var items: [GeneratedPackingItem]
}

@available(iOS 26.0, *)
@Generable
struct GeneratedPackingItem {
    @Guide(description: "A short item name in sentence case, such as 'Rain jacket' or 'Warm sweater'")
    var name: String
    @Guide(description: "How many to pack", .range(1...14))
    var quantity: Int
    @Guide(description: "Why, in 6 words or fewer, mentioning the weather, such as 'Rain likely on 2 days'")
    var reason: String
    @Guide(description: "True for clothing and shoes, false for things like an umbrella or sunglasses")
    var isClothing: Bool
}

@available(iOS 26.0, *)
private enum OnDeviceClothingModel {
    enum Failure: Error { case unavailable }

    static func suggest(for weather: TripWeatherSummary, travelMode: TravelMode?,
                        existingItems: [String]) async throws -> [ClothingSuggestion] {
        guard case .available = SystemLanguageModel.default.availability else { throw Failure.unavailable }

        let session = LanguageModelSession(instructions: """
            You help people pack for trips. Suggest clothing, shoes and weather gear (rain jacket, \
            umbrella, sun hat, gloves) that suit the weather described. Suggest 6 to \(ClothingSuggester.maxSuggestions) items. \
            Size quantities to the trip length, assuming laundry after a week. \
            Do not suggest bags, toiletries, documents, electronics or anything already packed. \
            Give each item a short, general reason based only on the weather given, such as \
            "Cool evenings" or "Chance of rain". Never put numbers in a reason. Only suggest rain gear \
            if rain is mentioned, snow gear if snow is mentioned, and sun gear only if it's warm or hot.
            """)
        var prompt = """
            Trip length: \(weather.tripDays) day\(weather.tripDays == 1 ? "" : "s")
            Going to: \(weather.places.joined(separator: ", "))
            Weather (\(weather.isForecast ? "forecast" : "typical for the dates")): \(weather.modelDescription)
            """
        if let travelMode { prompt += "\nGetting there: \(travelMode.title.lowercased())" }
        if !existingItems.isEmpty {
            prompt += "\nAlready packed: \(existingItems.prefix(60).joined(separator: ", "))"
        }

        let response = try await session.respond(to: prompt, generating: GeneratedPackingList.self)
        return response.content.items.compactMap { item in
            let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return nil }
            return ClothingSuggestion(name: String(name.prefix(60)), quantity: min(max(item.quantity, 1), 14),
                                      reason: item.reason.trimmingCharacters(in: .whitespacesAndNewlines),
                                      category: item.isClothing ? .clothes : .other)
        }
    }
}
#endif
