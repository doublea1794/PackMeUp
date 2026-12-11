import Testing
import Foundation
import SwiftData
@testable import ForgetNothing

private func calendar(_ identifier: String) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: identifier)!
    return calendar
}

private let newYork = calendar("America/New_York")
private let lisbon = calendar("Europe/Lisbon")

private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0, in calendar: Calendar) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
}

/// Lisbon day starts, for the days a plan should hold.
private func lisbonDays(_ year: Int, _ month: Int, _ days: ClosedRange<Int>) -> [Date] {
    days.map { date(year, month, $0, in: lisbon) }
}

/// Which weather a trip shows, worked out from its dates and today.
struct WeatherPlanTests {
    /// Dec 10, 2026, mid-morning in New York.
    let now = date(2026, 12, 10, hour: 10, in: newYork)

    private func plan(_ start: Date, _ end: Date? = nil, now: Date? = nil) -> WeatherPlan {
        WeatherPlan.make(tripStart: start, tripEnd: end, now: now ?? self.now,
                         userCalendar: newYork, destinationCalendar: lisbon)
    }

    @Test func aTripWithinTenDaysGetsTheForecast() {
        let result = plan(date(2026, 12, 12, hour: 9, in: newYork), date(2026, 12, 14, in: newYork))
        #expect(result == .forecast(days: lisbonDays(2026, 12, 12...14), laterDays: 0))
    }

    @Test func daysPastTheForecastWaitForIt() {
        // The forecast runs to Dec 19: today and the next nine days.
        let result = plan(date(2026, 12, 17, in: newYork), date(2026, 12, 22, in: newYork))
        #expect(result == .forecast(days: lisbonDays(2026, 12, 17...19), laterDays: 3))
    }

    @Test func aTripFurtherOutShowsWhatsTypical() {
        let result = plan(date(2027, 1, 5, in: newYork), date(2027, 1, 7, in: newYork))
        // On Dec 27 the forecast reaches Jan 5.
        #expect(result == .typical(days: lisbonDays(2027, 1, 5...7), forecastStarts: date(2026, 12, 27, in: lisbon)))
    }

    @Test func aTripThatIsOverShowsNothing() {
        #expect(plan(date(2026, 12, 1, in: newYork), date(2026, 12, 3, in: newYork)) == .past)
    }

    @Test func aTripUnderWayShowsTheDaysLeft() {
        let result = plan(date(2026, 12, 8, in: newYork), date(2026, 12, 12, in: newYork))
        #expect(result == .forecast(days: lisbonDays(2026, 12, 10...12), laterDays: 0))
    }

    @Test func aOneDayTripHasOneDay() {
        #expect(plan(date(2026, 12, 11, hour: 15, in: newYork)) == .forecast(days: lisbonDays(2026, 12, 11...11), laterDays: 0))
    }

    @Test func todayIsTodayAtTheDestination() {
        // 9 p.m. in New York is already Dec 11 in Lisbon, so Dec 10 is over there.
        let late = date(2026, 12, 10, hour: 21, in: newYork)
        let result = plan(date(2026, 12, 10, in: newYork), date(2026, 12, 12, in: newYork), now: late)
        #expect(result == .forecast(days: lisbonDays(2026, 12, 11...12), laterDays: 0))
    }

    @Test func pickedDatesStayTheSameDaysAtTheDestination() {
        // Dec 20 at 11 p.m. in Los Angeles is already Dec 21 in Tokyo, but the trip starts Dec 20.
        let losAngeles = calendar("America/Los_Angeles")
        let tokyo = calendar("Asia/Tokyo")
        let days = WeatherPlan.tripDays(start: date(2026, 12, 20, hour: 23, in: losAngeles),
                                        end: date(2026, 12, 21, hour: 23, in: losAngeles),
                                        userCalendar: losAngeles, destinationCalendar: tokyo)
        #expect(days == [date(2026, 12, 20, in: tokyo), date(2026, 12, 21, in: tokyo)])
    }

    @Test func longTripsShowTheirFirstTwoWeeks() {
        let days = WeatherPlan.tripDays(start: date(2026, 12, 12, in: newYork), end: date(2027, 1, 10, in: newYork),
                                        userCalendar: newYork, destinationCalendar: lisbon)
        #expect(days.count == WeatherPlan.maxTripDays)
        #expect(days.first == date(2026, 12, 12, in: lisbon))
    }

    @Test func anEndBeforeTheStartIsAOneDayTrip() {
        let days = WeatherPlan.tripDays(start: date(2026, 12, 12, in: newYork), end: date(2026, 12, 10, in: newYork),
                                        userCalendar: newYork, destinationCalendar: lisbon)
        #expect(days == [date(2026, 12, 12, in: lisbon)])
    }
}

/// "Typical" weather and how weather reads.
struct WeatherSummaryTests {
    private func day(high: Double, low: Double, rain: Double = 0, snow: Double = 0) -> DailyWeather {
        DailyWeather(date: .now, highCelsius: high, lowCelsius: low, precipitationChance: 0,
                     precipitationMillimeters: rain, snowfallMillimeters: snow, symbolName: "sun.max")
    }

    @Test func typicalAveragesTheDays() throws {
        let typical = try #require(TypicalWeather(days: [
            day(high: 20, low: 10),
            day(high: 10, low: 0, rain: 5, snow: 20),
            day(high: 15, low: 5, rain: 0.5),
            day(high: 15, low: 5, rain: 1),
        ]))
        #expect(typical.averageHighCelsius == 15)
        #expect(typical.averageLowCelsius == 5)
        // At least 1 mm counts as a wet day; at least 1 cm of snow as a snowy one.
        #expect(typical.wetDayShare == 0.5)
        #expect(typical.snowDayShare == 0.25)
        #expect(typical.dayCount == 4)
    }

    @Test func noDaysIsNoTypicalWeather() {
        #expect(TypicalWeather(days: []) == nil)
    }

    @Test func temperaturesUseTheUsersUnits() {
        #expect(WeatherFormat.temperature(18, locale: Locale(identifier: "en_US")) == "64°")
        #expect(WeatherFormat.temperature(18, locale: Locale(identifier: "en_GB")) == "18°")
        #expect(WeatherFormat.temperature(-3.4, locale: Locale(identifier: "en_GB")) == "-3°")
        #expect(WeatherFormat.temperature(-0.4, locale: Locale(identifier: "en_GB")) == "0°")
    }

    @Test func chancesRoundToTensLikeTheWeatherApp() {
        let us = Locale(identifier: "en_US")
        #expect(WeatherFormat.chance(0.34, locale: us) == "30%")
        #expect(WeatherFormat.chance(0.96, locale: us) == "100%")
        #expect(WeatherFormat.chance(1.4, locale: us) == "100%")
    }

    @Test func wetDaysReadAsAShareOfTen() throws {
        func text(wet: [Double], snow: Double = 0) throws -> String {
            let days = wet.map { day(high: 10, low: 0, rain: $0, snow: snow) }
            return WeatherFormat.typicalWetDays(try #require(TypicalWeather(days: days)))
        }
        #expect(try text(wet: Array(repeating: 0, count: 10)) == "Usually dry")
        #expect(try text(wet: [2, 2, 2] + Array(repeating: 0, count: 7)) == "Rain on about 3 in 10 days")
        #expect(try text(wet: Array(repeating: 3, count: 10)) == "Rain most days")
        #expect(try text(wet: [4, 4, 0, 0, 0], snow: 15) == "Rain or snow on about 4 in 10 days")
    }

    @Test func typicalTemperaturesRead() throws {
        let typical = try #require(TypicalWeather(days: [day(high: 18, low: 11)]))
        #expect(WeatherFormat.typicalTemperatures(typical, locale: Locale(identifier: "en_GB"))
                == "Highs around 18°, lows around 11°")
    }
}

/// A stand-in for WeatherKit: one rainy day for each day asked for, and a record of each ask.
actor FakeWeatherFetcher: WeatherFetching {
    private(set) var requests: [Range<Date>] = []
    let returnsNothing: Bool

    init(returnsNothing: Bool = false) { self.returnsNothing = returnsNothing }

    func dailyWeather(latitude: Double, longitude: Double, start: Date, end: Date) async throws -> [DailyWeather] {
        requests.append(start..<end)
        guard !returnsNothing else { return [] }
        var days: [DailyWeather] = []
        var day = start
        while day < end {
            days.append(DailyWeather(date: day, highCelsius: 20, lowCelsius: 10, precipitationChance: 0.6,
                                     precipitationMillimeters: 3, snowfallMillimeters: 0, symbolName: "cloud.rain"))
            day = lisbon.date(byAdding: .day, value: 1, to: day)!
        }
        return days
    }

    func credit() async throws -> WeatherCredit {
        throw URLError(.notConnectedToInternet)
    }
}

final class TestClock: @unchecked Sendable {
    var now: Date
    init(_ now: Date) { self.now = now }
}

/// Loading weather and keeping it for a while.
struct WeatherStoreTests {
    let clock = TestClock(date(2026, 12, 10, hour: 10, in: newYork))

    private func store(_ fetcher: FakeWeatherFetcher, fileURL: URL? = nil) -> WeatherStore {
        let clock = clock
        return WeatherStore(fetcher: fetcher, fileURL: fileURL, now: { clock.now })
    }

    private let forecastPlan = WeatherPlan.forecast(days: lisbonDays(2026, 12, 12...14), laterDays: 0)

    @Test func theForecastHasJustTheTripsDays() async throws {
        let fetcher = FakeWeatherFetcher()
        let weather = try await store(fetcher).weather(latitude: 38.72, longitude: -9.14,
                                                       plan: forecastPlan, calendar: lisbon)
        guard case let .forecast(days, laterDays) = weather else {
            Issue.record("Expected a forecast, got \(String(describing: weather))")
            return
        }
        #expect(days.map(\.date) == lisbonDays(2026, 12, 12...14))
        #expect(laterDays == 0)
        // Asked for Dec 12 up to the start of Dec 15.
        #expect(await fetcher.requests == [date(2026, 12, 12, in: lisbon)..<date(2026, 12, 15, in: lisbon)])
    }

    @Test func aForecastIsKeptForThreeHours() async throws {
        let fetcher = FakeWeatherFetcher()
        let store = store(fetcher)
        _ = try await store.weather(latitude: 38.72, longitude: -9.14, plan: forecastPlan, calendar: lisbon)
        clock.now += 2 * 60 * 60
        _ = try await store.weather(latitude: 38.72, longitude: -9.14, plan: forecastPlan, calendar: lisbon)
        #expect(await fetcher.requests.count == 1)

        clock.now += 60 * 60 + 1
        _ = try await store.weather(latitude: 38.72, longitude: -9.14, plan: forecastPlan, calendar: lisbon)
        #expect(await fetcher.requests.count == 2)
    }

    @Test func nearbyTripsShareTheirWeather() async throws {
        let fetcher = FakeWeatherFetcher()
        let store = store(fetcher)
        _ = try await store.weather(latitude: 38.7223, longitude: -9.1393, plan: forecastPlan, calendar: lisbon)
        _ = try await store.weather(latitude: 38.7201, longitude: -9.1411, plan: forecastPlan, calendar: lisbon)
        #expect(await fetcher.requests.count == 1)
    }

    @Test func typicalLooksAroundTheTripsDatesInPastYears() async throws {
        let fetcher = FakeWeatherFetcher()
        let plan = WeatherPlan.typical(days: lisbonDays(2027, 1, 5...7), forecastStarts: date(2026, 12, 27, in: lisbon))
        let weather = try await store(fetcher).weather(latitude: 38.72, longitude: -9.14, plan: plan, calendar: lisbon)
        guard case let .typical(typical, days, forecastStarts) = weather else {
            Issue.record("Expected typical weather, got \(String(describing: weather))")
            return
        }
        // A week either side of Jan 5–7, last year and the year before (asked at once): 17 days each.
        #expect(Set(await fetcher.requests) == [
            date(2025, 12, 29, in: lisbon)..<date(2026, 1, 15, in: lisbon),
            date(2024, 12, 29, in: lisbon)..<date(2025, 1, 15, in: lisbon),
        ])
        #expect(typical.dayCount == 34)
        #expect(typical.averageHighCelsius == 20)
        #expect(typical.wetDayShare == 1)
        #expect(days == lisbonDays(2027, 1, 5...7))
        #expect(forecastStarts == date(2026, 12, 27, in: lisbon))
    }

    @Test func aTripThatIsOverLoadsNothing() async throws {
        let fetcher = FakeWeatherFetcher()
        let weather = try await store(fetcher).weather(latitude: 38.72, longitude: -9.14, plan: .past, calendar: lisbon)
        #expect(weather == nil)
        #expect(await fetcher.requests.isEmpty)
    }

    @Test func noWeatherForTheDaysIsAnError() async {
        let fetcher = FakeWeatherFetcher(returnsNothing: true)
        let store = store(fetcher)
        await #expect(throws: WeatherError.self) {
            try await store.weather(latitude: 38.72, longitude: -9.14, plan: forecastPlan, calendar: lisbon)
        }
    }

    @Test func theCacheOutlivesTheApp() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("weather-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }

        let first = FakeWeatherFetcher()
        _ = try await store(first, fileURL: file).weather(latitude: 38.72, longitude: -9.14,
                                                          plan: forecastPlan, calendar: lisbon)
        let second = FakeWeatherFetcher()
        let weather = try await store(second, fileURL: file).weather(latitude: 38.72, longitude: -9.14,
                                                                     plan: forecastPlan, calendar: lisbon)
        #expect(await second.requests.isEmpty)
        if case let .forecast(days, _) = weather {
            #expect(days.count == 3)
        } else {
            Issue.record("Expected the cached forecast")
        }
    }

    @Test func theCreditFallsBackWhenAppleWeatherCantBeReached() async {
        #expect(await store(FakeWeatherFetcher()).credit() == .fallback)
    }

    @Test func appleWeatherRequestsSpanAtMostTenDays() {
        let start = date(2025, 12, 14, in: lisbon)
        let day: TimeInterval = 24 * 60 * 60
        let chunks = AppleWeatherFetcher.chunks(start: start, end: start.addingTimeInterval(15 * day))
        #expect(chunks.count == 2)
        #expect(chunks.allSatisfy { $0.1.timeIntervalSince($0.0) <= 10 * day })
        #expect(chunks.first?.0 == start)
        #expect(chunks.last?.1 == start.addingTimeInterval(15 * day))
        #expect(chunks[0].1 == chunks[1].0)

        let short = AppleWeatherFetcher.chunks(start: start, end: start.addingTimeInterval(3 * day))
        #expect(short.count == 1)
    }
}

/// When a trip shows the weather card.
@MainActor
struct TripWeatherTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try ModelContainer(
            for: Trip.self, PackingItem.self, TripDestination.self, EssentialItem.self,
            SavedTripType.self, SavedTripTypeItem.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private let now = date(2026, 12, 10, hour: 10, in: newYork)
    private let lisbonPlace = DestinationPlace(name: "Lisbon", subtitle: "Portugal", latitude: 38.72, longitude: -9.14,
                                               countryCode: "PT", timeZoneIdentifier: "Europe/Lisbon")

    private func trip(start: Date? = nil, end: Date? = nil, places: [DestinationPlace]) -> Trip {
        let trip = Trip(name: "Lisbon weekend", date: start)
        trip.endDate = end
        context.insert(trip)
        places.forEach(trip.addDestination)
        return trip
    }

    @Test func onlyPlacesOnTheMapGetWeather() {
        let named = trip(start: date(2026, 12, 12, in: .current), places: [DestinationPlace(name: "Grandma's")])
        #expect(!named.showsWeather(now: now))

        let mapped = trip(start: date(2026, 12, 12, in: .current), places: [DestinationPlace(name: "Grandma's"), lisbonPlace])
        #expect(mapped.showsWeather(now: now))
        #expect(mapped.locatedDestinations.map(\.name) == ["Lisbon"])
    }

    @Test func aTripWithNoDatesStillShowsTheCardToAskForThem() {
        let trip = trip(places: [lisbonPlace])
        #expect(trip.showsWeather(now: now))
        #expect(trip.weatherPlan(for: trip.locatedDestinations[0], now: now) == nil)
    }

    @Test func aTripThatIsOverHidesTheCard() {
        let trip = trip(start: date(2026, 11, 20, in: .current), end: date(2026, 11, 22, in: .current), places: [lisbonPlace])
        #expect(!trip.showsWeather(now: now))
    }

    @Test func eachDestinationUsesItsOwnTimeZone() {
        let trip = trip(places: [lisbonPlace])
        #expect(trip.orderedDestinations[0].calendar.timeZone.identifier == "Europe/Lisbon")
    }
}
