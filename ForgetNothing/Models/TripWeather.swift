import Foundation

/// One day's weather at a destination, forecast or from a past year, in metric.
/// Our own type rather than WeatherKit's, so it can be cached and tested without WeatherKit.
struct DailyWeather: Codable, Hashable, Sendable {
    /// Start of the day in the destination's time zone.
    var date: Date
    var highCelsius: Double
    var lowCelsius: Double
    /// 0...1.
    var precipitationChance: Double
    /// Rain, snow and the rest as liquid.
    var precipitationMillimeters: Double
    /// Depth of fresh snow.
    var snowfallMillimeters: Double
    /// SF Symbol for the day's condition.
    var symbolName: String
}

/// What a destination is usually like on the trip's dates, worked out from the same dates in
/// past years. Shown while the trip is still beyond the 10-day forecast.
struct TypicalWeather: Codable, Hashable, Sendable {
    var averageHighCelsius: Double
    var averageLowCelsius: Double
    /// Share of days with at least 1 mm of rain or snow (the usual "wet day" in climate records).
    var wetDayShare: Double
    /// Share of days with at least 1 cm of fresh snow.
    var snowDayShare: Double
    var dayCount: Int

    init?(days: [DailyWeather]) {
        guard !days.isEmpty else { return nil }
        let count = Double(days.count)
        averageHighCelsius = days.map(\.highCelsius).reduce(0, +) / count
        averageLowCelsius = days.map(\.lowCelsius).reduce(0, +) / count
        wetDayShare = Double(days.filter { $0.precipitationMillimeters >= 1 }.count) / count
        snowDayShare = Double(days.filter { $0.snowfallMillimeters >= 10 }.count) / count
        dayCount = days.count
    }
}

/// Which weather a trip can show for one destination today.
enum WeatherPlan: Equatable, Sendable {
    /// The trip is over, so there's nothing to show.
    case past
    /// Some of the trip's days are in the forecast. `laterDays` more come into range later.
    case forecast(days: [Date], laterDays: Int)
    /// The trip is further out than the forecast: show what's typical, and when the forecast starts.
    case typical(days: [Date], forecastStarts: Date)

    /// WeatherKit's daily forecast covers today and the next 9 days.
    static let forecastLength = 10
    /// Longer trips show their first two weeks.
    static let maxTripDays = 14

    /// - Parameters:
    ///   - tripStart, tripEnd: the trip's dates as picked, in `userCalendar`. A one-day trip has no end.
    ///   - destinationCalendar: a Gregorian calendar in the destination's time zone.
    static func make(tripStart: Date, tripEnd: Date?, now: Date,
                     userCalendar: Calendar = .current, destinationCalendar: Calendar) -> WeatherPlan {
        let days = tripDays(start: tripStart, end: tripEnd ?? tripStart,
                            userCalendar: userCalendar, destinationCalendar: destinationCalendar)
        let today = destinationCalendar.startOfDay(for: now)
        let upcoming = days.filter { $0 >= today }
        guard let first = upcoming.first,
              let lastForecastDay = destinationCalendar.date(byAdding: .day, value: forecastLength - 1, to: today)
        else { return .past }

        let inForecast = upcoming.filter { $0 <= lastForecastDay }
        if !inForecast.isEmpty {
            return .forecast(days: inForecast, laterDays: upcoming.count - inForecast.count)
        }
        let starts = destinationCalendar.date(byAdding: .day, value: -(forecastLength - 1), to: first) ?? first
        return .typical(days: upcoming, forecastStarts: starts)
    }

    /// The trip's days as the user picked them (Dec 21 means Dec 21 wherever they're going),
    /// as day starts in the destination's time zone. At most `maxTripDays`.
    static func tripDays(start: Date, end: Date, userCalendar: Calendar, destinationCalendar: Calendar) -> [Date] {
        let firstDay = userCalendar.dateComponents([.year, .month, .day], from: start)
        let lastDay = userCalendar.dateComponents([.year, .month, .day], from: max(start, end))
        guard let first = destinationCalendar.date(from: firstDay),
              let last = destinationCalendar.date(from: lastDay) else { return [] }
        var days: [Date] = []
        var day = first
        while day <= last, days.count < maxTripDays {
            days.append(day)
            guard let next = destinationCalendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return days
    }
}

/// The weather a trip shows for one destination.
enum DestinationWeather: Equatable, Sendable {
    case forecast([DailyWeather], laterDays: Int)
    case typical(TypicalWeather, days: [Date], forecastStarts: Date)
}

extension TripDestination {
    /// A Gregorian calendar in the destination's time zone (the device's when search didn't give one).
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? .current
        return calendar
    }
}

extension Trip {
    /// Destinations that search found on the map, in trip order. Only these can show weather.
    var locatedDestinations: [TripDestination] {
        orderedDestinations.filter(\.hasCoordinates)
    }

    /// The weather plan for one destination, or nil when the trip has no dates yet.
    func weatherPlan(for destination: TripDestination, now: Date = .now) -> WeatherPlan? {
        guard let date else { return nil }
        return WeatherPlan.make(tripStart: date, tripEnd: endDate, now: now,
                                destinationCalendar: destination.calendar)
    }

    /// Whether the trip shows a weather card: it goes somewhere on the map and hasn't ended.
    /// With no dates yet, the card asks for them.
    func showsWeather(now: Date = .now) -> Bool {
        let located = locatedDestinations
        guard !located.isEmpty else { return false }
        guard date != nil else { return true }
        return located.contains { weatherPlan(for: $0, now: now) != .past }
    }
}

/// Words and numbers for weather, in the user's units (°F in the US, °C elsewhere).
enum WeatherFormat {
    /// "64°" in the US, "18°" elsewhere: the locale's weather unit, with a bare degree sign
    /// like the Weather app (measurement formatting gives "18°C" in some locales).
    static func temperature(_ celsius: Double, locale: Locale = .current) -> String {
        let unit = UnitTemperature(forLocale: locale, usage: .weather)
        let value = Measurement(value: celsius, unit: UnitTemperature.celsius).converted(to: unit).value
        // Rounded as an Int, so -0.4 shows as 0 rather than "-0".
        return Int(value.rounded()).formatted(.number.locale(locale)) + "°"
    }

    /// Rounded to the nearest 10%, like the Weather app: "40%".
    static func chance(_ value: Double, locale: Locale = .current) -> String {
        let rounded = (min(max(value, 0), 1) * 10).rounded() / 10
        return rounded.formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }

    /// "Highs around 64°, lows around 52°"
    static func typicalTemperatures(_ typical: TypicalWeather, locale: Locale = .current) -> String {
        "Highs around \(temperature(typical.averageHighCelsius, locale: locale)), "
            + "lows around \(temperature(typical.averageLowCelsius, locale: locale))"
    }

    /// "Usually dry", "Rain on about 3 in 10 days", "Rain or snow most days".
    static func typicalWetDays(_ typical: TypicalWeather) -> String {
        let tenths = Int((typical.wetDayShare * 10).rounded())
        let what = typical.snowDayShare >= 0.05 ? "Rain or snow" : "Rain"
        switch tenths {
        case 0: return "Usually dry"
        case 10: return "\(what) most days"
        default: return "\(what) on about \(tenths) in 10 days"
        }
    }
}
