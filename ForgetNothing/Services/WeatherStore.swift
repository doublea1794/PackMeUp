import Foundation
import CoreLocation
import WeatherKit

/// Where weather comes from: WeatherKit in the app, a fake in tests and for demo screenshots.
protocol WeatherFetching: Sendable {
    /// Daily weather for the days starting in `start..<end` (forecast or past days).
    func dailyWeather(latitude: Double, longitude: Double, start: Date, end: Date) async throws -> [DailyWeather]
    /// The data credit WeatherKit requires wherever its weather appears.
    func credit() async throws -> WeatherCredit
}

/// Apple Weather's mark and its legal attribution page.
struct WeatherCredit: Equatable, Sendable {
    /// The " Weather" mark for light and dark backgrounds. Nil shows the words instead.
    var lightMarkURL: URL?
    var darkMarkURL: URL?
    var legalPageURL: URL

    static let fallback = WeatherCredit(
        lightMarkURL: nil, darkMarkURL: nil,
        legalPageURL: URL(string: "https://weatherkit.apple.com/legal-attribution.html")!)
}

enum WeatherError: Error {
    /// WeatherKit answered but had nothing for those days.
    case noData
}

/// Loads the weather a trip shows and keeps it for a while, so opening a trip again doesn't
/// call WeatherKit again: forecasts for 3 hours, past years (for "typical") for 30 days.
/// The cache is a file in Caches: disposable, and kept out of SwiftData and its future sync.
actor WeatherStore {
    static let shared: WeatherStore = {
        // Demo weather is kept in memory only, so it never shows up later as real weather.
        if CommandLine.arguments.contains("-demoData") {
            return WeatherStore(fetcher: DemoWeatherFetcher(), fileURL: nil)
        }
        return WeatherStore(
            fetcher: AppleWeatherFetcher(),
            fileURL: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
                .appendingPathComponent("weather-cache.json"))
    }()

    static let forecastMaxAge: TimeInterval = 3 * 60 * 60
    static let historyMaxAge: TimeInterval = 30 * 24 * 60 * 60
    /// "Typical" looks at this many past years, at the trip's dates and `pastPaddingDays` either
    /// side of them, so even a weekend trip averages a month or so of days.
    static let pastYears = 2
    static let pastPaddingDays = 7

    private struct Entry: Codable {
        var fetchedAt: Date
        var days: [DailyWeather]
    }

    private let fetcher: WeatherFetching
    private let fileURL: URL?
    private let now: @Sendable () -> Date
    private var entries: [String: Entry]?
    private var cachedCredit: WeatherCredit?

    init(fetcher: WeatherFetching, fileURL: URL?, now: @escaping @Sendable () -> Date = { .now }) {
        self.fetcher = fetcher
        self.fileURL = fileURL
        self.now = now
    }

    /// The weather for one destination, following its plan. Nil once the trip is over.
    func weather(latitude: Double, longitude: Double, plan: WeatherPlan,
                 calendar: Calendar) async throws -> DestinationWeather? {
        switch plan {
        case .past:
            return nil

        case let .forecast(days, laterDays):
            guard let first = days.first, let last = days.last else { return nil }
            let fetched = try await dailyWeather(latitude: latitude, longitude: longitude,
                                                 first: first, last: last, calendar: calendar,
                                                 maxAge: Self.forecastMaxAge)
            let tripDays = fetched.filter { day in days.contains { calendar.isDate($0, inSameDayAs: day.date) } }
            guard !tripDays.isEmpty else { throw WeatherError.noData }
            return .forecast(tripDays.sorted { $0.date < $1.date }, laterDays: laterDays)

        case let .typical(days, forecastStarts):
            guard let first = days.first, let last = days.last else { return nil }
            let past = try await withThrowingTaskGroup(of: [DailyWeather].self) { group in
                for yearsBack in 1...Self.pastYears {
                    guard let pastFirst = calendar.date(byAdding: DateComponents(year: -yearsBack, day: -Self.pastPaddingDays), to: first),
                          let pastLast = calendar.date(byAdding: DateComponents(year: -yearsBack, day: Self.pastPaddingDays), to: last)
                    else { continue }
                    group.addTask {
                        try await self.dailyWeather(latitude: latitude, longitude: longitude,
                                                    first: pastFirst, last: pastLast, calendar: calendar,
                                                    maxAge: Self.historyMaxAge)
                    }
                }
                return try await group.reduce(into: []) { $0 += $1 }
            }
            guard let typical = TypicalWeather(days: past) else { throw WeatherError.noData }
            return .typical(typical, days: days, forecastStarts: forecastStarts)
        }
    }

    func credit() async -> WeatherCredit {
        if let cachedCredit { return cachedCredit }
        let credit = (try? await fetcher.credit()) ?? .fallback
        cachedCredit = credit
        return credit
    }

    // MARK: Cache

    private func dailyWeather(latitude: Double, longitude: Double, first: Date, last: Date,
                              calendar: Calendar, maxAge: TimeInterval) async throws -> [DailyWeather] {
        let end = calendar.date(byAdding: .day, value: 1, to: last) ?? last
        // Two decimal places is about a kilometre: close enough to share between trips.
        let key = String(format: "%.2f,%.2f,%.0f,%.0f", latitude, longitude,
                         first.timeIntervalSince1970, end.timeIntervalSince1970)
        var entries = loadedEntries()
        if let entry = entries[key], now().timeIntervalSince(entry.fetchedAt) < maxAge {
            return entry.days
        }
        let days = try await fetcher.dailyWeather(latitude: latitude, longitude: longitude, start: first, end: end)
        entries = loadedEntries() // another load may have finished while this one waited
        entries[key] = Entry(fetchedAt: now(), days: days)
        entries = entries.filter { now().timeIntervalSince($0.value.fetchedAt) < Self.historyMaxAge }
        self.entries = entries
        save(entries)
        return days
    }

    private func loadedEntries() -> [String: Entry] {
        if let entries { return entries }
        let loaded = fileURL.flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode([String: Entry].self, from: $0) } ?? [:]
        entries = loaded
        return loaded
    }

    private func save(_ entries: [String: Entry]) {
        guard let fileURL, let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

// MARK: - WeatherKit

struct AppleWeatherFetcher: WeatherFetching {
    /// WeatherKit turns down a daily request (HTTP 400) for a longer span than this.
    static let maxDaysPerRequest = 10

    func dailyWeather(latitude: Double, longitude: Double, start: Date, end: Date) async throws -> [DailyWeather] {
        let location = CLLocation(latitude: latitude, longitude: longitude)
        var days: [DailyWeather] = []
        for (chunkStart, chunkEnd) in Self.chunks(start: start, end: end) {
            let forecast = try await WeatherService.shared.weather(
                for: location, including: .daily(startDate: chunkStart, endDate: chunkEnd))
            days += forecast.forecast.map(DailyWeather.init)
        }
        return days
    }

    /// Splits start..<end into back-to-back spans of at most `maxDaysPerRequest` days.
    static func chunks(start: Date, end: Date) -> [(Date, Date)] {
        let span = TimeInterval(maxDaysPerRequest * 24 * 60 * 60)
        var result: [(Date, Date)] = []
        var chunkStart = start
        while chunkStart < end {
            let chunkEnd = min(chunkStart.addingTimeInterval(span), end)
            result.append((chunkStart, chunkEnd))
            chunkStart = chunkEnd
        }
        return result
    }

    func credit() async throws -> WeatherCredit {
        let attribution = try await WeatherService.shared.attribution
        return WeatherCredit(lightMarkURL: attribution.combinedMarkLightURL,
                             darkMarkURL: attribution.combinedMarkDarkURL,
                             legalPageURL: attribution.legalPageURL)
    }
}

extension DailyWeather {
    init(_ day: DayWeather) {
        let precipitation: Double
        let snowfall: Double
        if #available(iOS 18.0, *) {
            precipitation = day.precipitationAmountByType.precipitation.converted(to: .millimeters).value
            snowfall = day.precipitationAmountByType.snowfallAmount.amount.converted(to: .millimeters).value
        } else {
            snowfall = day.snowfallAmount.converted(to: .millimeters).value
            // Before iOS 18 the amount is rain only; fresh snow is roughly a tenth as much water.
            precipitation = day.precipitationAmount.converted(to: .millimeters).value + snowfall / 10
        }
        self.init(date: day.date,
                  highCelsius: day.highTemperature.converted(to: .celsius).value,
                  lowCelsius: day.lowTemperature.converted(to: .celsius).value,
                  precipitationChance: day.precipitationChance,
                  precipitationMillimeters: precipitation,
                  snowfallMillimeters: snowfall,
                  symbolName: day.symbolName)
    }
}

// MARK: - Demo

/// Made-up but believable weather for App Store screenshots (`-demoData`), with no network.
struct DemoWeatherFetcher: WeatherFetching {
    private static let pattern: [(high: Double, low: Double, chance: Double, rain: Double, symbol: String)] = [
        (19, 12, 0.1, 0, "sun.max.fill"),
        (17, 11, 0.3, 0.5, "cloud.sun.fill"),
        (15, 10, 0.7, 6, "cloud.rain.fill"),
        (16, 10, 0.4, 1.5, "cloud.drizzle.fill"),
        (18, 11, 0.1, 0, "sun.max.fill"),
        (17, 12, 0.2, 0, "cloud.fill"),
        (20, 13, 0.0, 0, "sun.max.fill"),
    ]

    func dailyWeather(latitude: Double, longitude: Double, start: Date, end: Date) async throws -> [DailyWeather] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        var days: [DailyWeather] = []
        var day = start
        while day < end {
            let index = (calendar.ordinality(of: .day, in: .era, for: day) ?? 0) % Self.pattern.count
            let sample = Self.pattern[index]
            // Cooler further from the equator.
            let shift = (abs(latitude) - 38) * -0.4
            days.append(DailyWeather(date: day, highCelsius: sample.high + shift, lowCelsius: sample.low + shift,
                                     precipitationChance: sample.chance, precipitationMillimeters: sample.rain,
                                     snowfallMillimeters: 0, symbolName: sample.symbol))
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return days
    }

    func credit() async throws -> WeatherCredit { .fallback }
}
