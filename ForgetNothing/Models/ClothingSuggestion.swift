import Foundation

/// A piece of clothing (or rain gear) suggested for a trip's weather. The user picks which to add.
struct ClothingSuggestion: Identifiable, Hashable, Sendable {
    var id = UUID()
    var name: String
    var quantity: Int
    /// Why it's suggested, in a few words: "Rain on 2 days".
    var reason: String
    /// Clothes, except things like an umbrella.
    var category: ItemCategory = .clothes
}

/// The weather of a whole trip, across its destinations, boiled down to what decides clothing.
struct TripWeatherSummary: Equatable, Sendable {
    var lowestCelsius: Double
    var highestCelsius: Double
    /// Days likely to see rain or snow.
    var wetDays: Int
    var snowDays: Int
    /// For typical weather: the share of days with rain or snow, and with snow (0...1).
    var wetShare: Double = 0
    var snowShare: Double = 0
    /// The trip's length in days.
    var tripDays: Int
    /// From the forecast, or what's typical for the dates.
    var isForecast: Bool
    var places: [String]

    /// Nil when no destination has weather yet.
    init?(weather: [(place: String, weather: DestinationWeather)], tripDays: Int) {
        guard !weather.isEmpty else { return nil }
        var lows: [Double] = [], highs: [Double] = []
        var wet = 0, snow = 0
        var wetShare = 0.0, snowShare = 0.0
        var forecast = false
        for (_, entry) in weather {
            switch entry {
            case let .forecast(days, _):
                forecast = true
                lows += days.map(\.lowCelsius)
                highs += days.map(\.highCelsius)
                wet = max(wet, days.filter { $0.precipitationChance >= 0.4 || $0.precipitationMillimeters >= 1 }.count)
                snow = max(snow, days.filter { $0.snowfallMillimeters >= 10 || $0.symbolName.contains("snow") }.count)
            case let .typical(typical, days, _):
                lows.append(typical.averageLowCelsius)
                highs.append(typical.averageHighCelsius)
                wetShare = max(wetShare, typical.wetDayShare)
                snowShare = max(snowShare, typical.snowDayShare)
            }
        }
        guard let low = lows.min(), let high = highs.max() else { return nil }
        lowestCelsius = low
        highestCelsius = high
        wetDays = wet
        snowDays = snow
        self.wetShare = wetShare
        self.snowShare = snowShare
        self.tripDays = max(1, tripDays)
        isForecast = forecast
        places = weather.map(\.place)
    }

    init(lowestCelsius: Double, highestCelsius: Double, wetDays: Int = 0, snowDays: Int = 0,
         wetShare: Double = 0, snowShare: Double = 0, tripDays: Int, isForecast: Bool, places: [String]) {
        self.wetShare = wetShare
        self.snowShare = snowShare
        self.lowestCelsius = lowestCelsius
        self.highestCelsius = highestCelsius
        self.wetDays = wetDays
        self.snowDays = snowDays
        self.tripDays = max(1, tripDays)
        self.isForecast = isForecast
        self.places = places
    }

    /// Worth packing for rain: rain in the forecast, or on at least 2 in 10 days usually.
    var expectsRain: Bool { wetDays > 0 || wetShare >= 0.2 }
    var expectsSnow: Bool { snowDays > 0 || snowShare >= 0.1 }

    /// "Rain likely on 2 of 4 days", "Rain on about 3 in 10 days", or nil when dry.
    var wetText: String? {
        let what = expectsSnow ? "Snow" : "Rain"
        if snowDays > 0 || (wetDays > 0 && !expectsSnow) {
            let days = snowDays > 0 ? snowDays : wetDays
            return tripDays == 1 ? "\(what) likely" : "\(what) likely on \(days) of \(tripDays) days"
        }
        let share = expectsSnow ? max(snowShare, wetShare) : wetShare
        let tenths = Int((share * 10).rounded())
        guard tenths > 0 else { return nil }
        return tenths >= 10 ? "\(what) most days" : "\(what) on about \(tenths) in 10 days"
    }

    /// How the temperatures feel, for the on-device model, which misreads bare numbers.
    static func feel(_ celsius: Double) -> String {
        switch celsius {
        case ..<0: "freezing"
        case ..<8: "cold"
        case ..<16: "cool"
        case ..<22: "mild"
        case ..<28: "warm"
        default: "hot"
        }
    }

    /// For the on-device model: Celsius with units, words for how it feels, and the rain.
    /// "Lows around 8°C (cold), highs around 15°C (cool). Rain on about 3 in 10 days."
    var modelDescription: String {
        let low = Int(lowestCelsius.rounded()), high = Int(highestCelsius.rounded())
        var text = "Lows around \(low)°C (\(Self.feel(lowestCelsius))), "
            + "highs around \(high)°C (\(Self.feel(highestCelsius))). "
        text += (wetText ?? "Dry") + "."
        return text
    }

    /// "Lows of 41°, highs of 64°, rain on about 3 in 10 days" in the user's units.
    func description(locale: Locale = .current) -> String {
        let text = "Lows of \(WeatherFormat.temperature(lowestCelsius, locale: locale)), "
            + "highs of \(WeatherFormat.temperature(highestCelsius, locale: locale))"
        return text + ", " + (wetText?.lowercased() ?? "dry")
    }
}

/// Suggestions worked out from simple temperature and rain rules. Used when on-device AI isn't
/// available, and as a check that the basics are always there.
enum ClothingRules {
    /// Days of clothes to pack before assuming laundry.
    static let maxDaysOfClothes = 7

    static func suggestions(for weather: TripWeatherSummary) -> [ClothingSuggestion] {
        let days = min(weather.tripDays, maxDaysOfClothes)
        let low = weather.lowestCelsius, high = weather.highestCelsius
        var list: [ClothingSuggestion] = []
        func add(_ name: String, _ quantity: Int, _ reason: String, _ category: ItemCategory = .clothes) {
            list.append(ClothingSuggestion(name: name, quantity: max(1, quantity), reason: reason, category: category))
        }

        add("Underwear", days + 1, "One per day, plus a spare")
        add("Socks", days + 1, "One pair per day, plus a spare")

        if high >= 24 {
            add("T-shirts", days, "Highs of \(WeatherFormat.temperature(high))")
            add("Shorts", max(1, (days + 1) / 2), "Warm days")
            add("Sun hat", 1, "Strong sun likely")
        } else if high >= 15 {
            add("Tops", days, "Mild days around \(WeatherFormat.temperature(high))")
        } else {
            add("Long-sleeve tops", days, "Cool days around \(WeatherFormat.temperature(high))")
        }

        if high >= 24 && low >= 15 {
            add("Light trousers or skirt", 1, "Warm evenings")
        } else {
            add("Trousers or jeans", max(1, days / 3), "Lows of \(WeatherFormat.temperature(low))")
        }

        if low < 3 {
            add("Winter coat", 1, "Near freezing at \(WeatherFormat.temperature(low))")
            add("Warm hat", 1, "Cold mornings and nights")
            add("Gloves", 1, "Cold mornings and nights")
            add("Thermal base layer", 2, "Freezing temperatures")
        } else if low < 10 {
            add("Warm jacket", 1, "Lows of \(WeatherFormat.temperature(low))")
            add("Sweater or fleece", 1, "Chilly evenings")
        } else if low < 16 {
            add("Light jacket", 1, "Cooler evenings")
        }

        if weather.expectsSnow {
            add("Snow boots", 1, weather.wetText ?? "Snow likely")
        }
        if weather.expectsRain {
            let reason = weather.wetText ?? "Rain likely"
            add("Rain jacket", 1, reason)
            add("Umbrella", 1, reason, .other)
        }

        add("Pajamas", 1, "For every night")
        add("Comfortable walking shoes", 1, "For getting around")
        if high >= 24 { add("Sandals", 1, "Warm weather") }
        return list
    }
}

extension Array where Element == ClothingSuggestion {
    /// Keeps AI suggestions honest about the weather: drops sun gear when it isn't warm, and rain
    /// or snow gear when none is expected, and gives rain and snow gear the real chance as their
    /// reason. A reason with a number in it is replaced, since the model makes those up.
    func checked(against weather: TripWeatherSummary) -> [ClothingSuggestion] {
        func has(_ words: [String], _ text: String) -> Bool {
            let text = text.lowercased()
            return words.contains { text.contains($0) }
        }
        let sun = ["sun", "sandal", "shorts", "swim", "flip-flop", "flip flop", "tank top"]
        let rain = ["rain", "umbrella", "waterproof", "poncho"]
        let snow = ["snow", "ski "]
        return compactMap { suggestion in
            var suggestion = suggestion
            let name = suggestion.name
            if has(sun, name) && weather.highestCelsius < 22 { return nil }
            if has(rain, name) && !weather.expectsRain { return nil }
            if has(snow, name) && !weather.expectsSnow { return nil }
            if has(rain + snow, name) {
                suggestion.reason = weather.wetText ?? suggestion.reason
            } else if suggestion.reason.contains(where: \.isNumber) {
                suggestion.reason = "For \(TripWeatherSummary.feel(weather.lowestCelsius)) mornings and evenings"
            }
            return suggestion
        }
    }

    /// Leaves out anything the trip already has (by name, ignoring case) and repeats.
    func removingItems(named existing: [String]) -> [ClothingSuggestion] {
        var seen = Set(existing.map { $0.lowercased().trimmingCharacters(in: .whitespaces) })
        return filter { seen.insert($0.name.lowercased().trimmingCharacters(in: .whitespaces)).inserted }
    }
}
