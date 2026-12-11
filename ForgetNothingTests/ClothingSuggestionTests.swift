import Testing
import Foundation
@testable import ForgetNothing

/// The weather summary behind clothing suggestions, and the rules used without on-device AI.
struct ClothingSuggestionTests {
    private func day(_ offset: Int, high: Double, low: Double, chance: Double = 0, rain: Double = 0,
                     snow: Double = 0) -> DailyWeather {
        DailyWeather(date: Date(timeIntervalSince1970: Double(offset) * 86_400), highCelsius: high, lowCelsius: low,
                     precipitationChance: chance, precipitationMillimeters: rain, snowfallMillimeters: snow,
                     symbolName: snow > 0 ? "cloud.snow.fill" : "sun.max.fill")
    }

    private func names(_ suggestions: [ClothingSuggestion]) -> [String] { suggestions.map(\.name) }

    @Test func summaryTakesTheExtremesAcrossPlaces() throws {
        let lisbon = DestinationWeather.forecast([day(0, high: 20, low: 12), day(1, high: 22, low: 14, chance: 0.6)],
                                                 laterDays: 0)
        let porto = DestinationWeather.forecast([day(0, high: 17, low: 9, rain: 3)], laterDays: 0)
        let summary = try #require(TripWeatherSummary(weather: [("Lisbon", lisbon), ("Porto", porto)], tripDays: 3))
        #expect(summary.lowestCelsius == 9)
        #expect(summary.highestCelsius == 22)
        #expect(summary.wetDays == 1)
        #expect(summary.isForecast)
        #expect(summary.places == ["Lisbon", "Porto"])
    }

    @Test func typicalWeatherKeepsTheChanceOfRain() throws {
        let typical = try #require(TypicalWeather(days: (0..<10).map {
            day($0, high: 15, low: 8, rain: $0 < 3 ? 4 : 0)
        }))
        let lisbon = DestinationWeather.typical(typical, days: [Date()], forecastStarts: Date())
        let summary = try #require(TripWeatherSummary(weather: [("Lisbon", lisbon)], tripDays: 1))
        #expect(!summary.isForecast)
        #expect(summary.expectsRain)
        #expect(summary.wetText == "Rain on about 3 in 10 days")
        #expect(names(ClothingRules.suggestions(for: summary)).contains("Rain jacket"))
    }

    @Test func dryWeatherSaysDry() {
        let weather = TripWeatherSummary(lowestCelsius: 10, highestCelsius: 20, tripDays: 3,
                                         isForecast: true, places: ["Madrid"])
        #expect(weather.wetText == nil)
        #expect(weather.description(locale: Locale(identifier: "en_GB")) == "Lows of 10°, highs of 20°, dry")
        // The model gets units and words, so 59°F in December doesn't read as warm.
        #expect(weather.modelDescription == "Lows around 10°C (cool), highs around 20°C (mild). Dry.")
    }

    @Test func noWeatherMeansNoSummary() {
        #expect(TripWeatherSummary(weather: [], tripDays: 3) == nil)
    }

    @Test func hotDryTripGetsSummerClothesAndNoRainGear() {
        let weather = TripWeatherSummary(lowestCelsius: 22, highestCelsius: 31, wetDays: 0, snowDays: 0,
                                         tripDays: 4, isForecast: true, places: ["Cancún"])
        let list = ClothingRules.suggestions(for: weather)
        #expect(names(list).contains("Shorts"))
        #expect(names(list).contains("Sandals"))
        #expect(!names(list).contains("Rain jacket"))
        #expect(!names(list).contains("Winter coat"))
        #expect(list.first { $0.name == "Socks" }?.quantity == 5)
    }

    @Test func coldWetTripGetsWarmLayersAndRainGear() {
        let weather = TripWeatherSummary(lowestCelsius: -2, highestCelsius: 6, wetDays: 2, snowDays: 1,
                                         tripDays: 12, isForecast: false, places: ["Oslo"])
        let list = ClothingRules.suggestions(for: weather)
        for item in ["Winter coat", "Gloves", "Rain jacket", "Snow boots"] {
            #expect(names(list).contains(item))
        }
        #expect(list.first { $0.name == "Umbrella" }?.category == .other)
        // Clothes for a week at most: laundry after that.
        #expect(list.first { $0.name == "Underwear" }?.quantity == ClothingRules.maxDaysOfClothes + 1)
    }

    @Test func aiSuggestionsAreCheckedAgainstTheWeather() {
        let weather = TripWeatherSummary(lowestCelsius: 8, highestCelsius: 15, wetShare: 0.3,
                                         tripDays: 1, isForecast: false, places: ["Lisbon"])
        let fromModel = [ClothingSuggestion(name: "Rain jacket", quantity: 1, reason: "Rain likely on 2 days"),
                         ClothingSuggestion(name: "Sunglasses", quantity: 1, reason: "Chance of sun"),
                         ClothingSuggestion(name: "Snow boots", quantity: 1, reason: "Snow"),
                         ClothingSuggestion(name: "Warm sweater", quantity: 1, reason: "Cool evenings"),
                         ClothingSuggestion(name: "Jeans", quantity: 1, reason: "Highs of 75°")]
        let checked = fromModel.checked(against: weather)
        #expect(names(checked) == ["Rain jacket", "Warm sweater", "Jeans"])
        #expect(checked[0].reason == "Rain on about 3 in 10 days")
        #expect(checked[1].reason == "Cool evenings")
        #expect(checked[2].reason == "For cool mornings and evenings")
    }

    @Test func suggestionsSkipWhatTheTripAlreadyHas() {
        let list = [ClothingSuggestion(name: "Socks", quantity: 3, reason: ""),
                    ClothingSuggestion(name: "Rain jacket", quantity: 1, reason: ""),
                    ClothingSuggestion(name: "rain jacket", quantity: 1, reason: "")]
        #expect(names(list.removingItems(named: ["socks "])) == ["Rain jacket"])
    }
}
