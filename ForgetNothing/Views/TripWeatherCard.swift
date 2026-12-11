import SwiftUI

/// The weather where a trip is going: each destination's forecast for the trip's days, or what's
/// typical there while the trip is further out than the forecast. Pro (docs/pro-tier.md, 3d):
/// free users see `TripWeatherProCard` instead.
struct TripWeatherCard: View {
    let trip: Trip
    var onAddDates: () -> Void

    @State private var states: [UUID: LoadState] = [:]
    @State private var credit: WeatherCredit?
    @State private var attempt = 0
    @State private var showingSuggestions = false

    private enum LoadState: Equatable {
        case loading
        case loaded(DestinationWeather)
        case failed
    }

    /// Destinations to show: on the map, and (once there are dates) with trip days still to come.
    private var destinations: [TripDestination] {
        trip.locatedDestinations.filter { trip.date == nil || trip.weatherPlan(for: $0) != .past }
    }

    /// Changes whenever something the weather depends on changes, so it loads again.
    private var loadKey: String {
        let dates = "\(trip.date?.timeIntervalSince1970 ?? 0)-\(trip.endDate?.timeIntervalSince1970 ?? 0)"
        let places = destinations.map {
            "\($0.uuid):\($0.latitude ?? 0),\($0.longitude ?? 0),\($0.timeZoneIdentifier ?? "")"
        }
        return ([dates, "\(attempt)"] + places).joined(separator: "|")
    }

    private var title: String {
        destinations.count == 1 ? "Weather in \(destinations[0].name)" : "Weather"
    }

    /// When the forecast reaches the trip, while it shows what's typical. Said once for all places.
    private var forecastStart: (date: Date, timeZone: TimeZone)? {
        destinations.compactMap { destination -> (date: Date, timeZone: TimeZone)? in
            guard case let .loaded(.typical(_, _, starts)) = states[destination.uuid] else { return nil }
            return (starts, destination.calendar.timeZone)
        }
        .min { $0.date < $1.date }
    }

    /// The trip's weather across every place that has loaded, for clothing suggestions.
    private var weatherSummary: TripWeatherSummary? {
        let loaded = destinations.compactMap { destination -> (place: String, weather: DestinationWeather)? in
            guard case let .loaded(weather) = states[destination.uuid] else { return nil }
            return (destination.name, weather)
        }
        return TripWeatherSummary(weather: loaded, tripDays: trip.dayCount)
    }

    private var hasLoadedWeather: Bool {
        states.values.contains { if case .loaded = $0 { true } else { false } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            Text(title)
                .font(.appHeadline)
                .foregroundStyle(Theme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            if trip.date == nil {
                noDates
            } else {
                ForEach(destinations) { destination in
                    destinationWeather(destination)
                }
                if let forecastStart {
                    Text("The forecast starts \(forecastStart.date.formatted(Date.FormatStyle(timeZone: forecastStart.timeZone).month(.wide).day())).")
                        .font(.appCaption)
                        .foregroundStyle(Theme.textSecondary)
                }
                if weatherSummary != nil {
                    Button { showingSuggestions = true } label: {
                        HStack(spacing: Space.xs + 2) {
                            Image(systemName: "sparkles")
                            Text("Suggest clothes")
                        }
                    }
                    .buttonStyle(SoftButtonStyle())
                    .accessibilityHint("Suggests clothes for this weather. You choose what to add.")
                }
                if hasLoadedWeather {
                    WeatherCreditRow(credit: credit ?? .fallback)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: CardRowMetrics.contentInset)
        .task(id: loadKey) { await load() }
        .sheet(isPresented: $showingSuggestions) {
            if let weatherSummary {
                ClothingSuggestionsSheet(trip: trip, weather: weatherSummary)
            }
        }
    }

    // MARK: Parts

    private var noDates: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Add your trip dates to see the forecast.")
                .font(.appSubhead)
                .foregroundStyle(Theme.textSecondary)
            Button(action: onAddDates) {
                HStack(spacing: Space.xs + 2) {
                    Image(systemName: "calendar")
                    Text("Add dates")
                }
            }
            .buttonStyle(SoftButtonStyle())
        }
    }

    @ViewBuilder
    private func destinationWeather(_ destination: TripDestination) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            if destinations.count > 1 {
                Text(destination.name)
                    .font(.appSubheadStrong)
                    .foregroundStyle(Theme.textPrimary)
            }
            switch states[destination.uuid] {
            case let .loaded(.forecast(days, laterDays)):
                ForecastStrip(days: days, calendar: destination.calendar)
                if laterDays > 0 {
                    Text(laterDays == 1 ? "The forecast for the last day comes nearer the time."
                                        : "The forecast for the other \(laterDays) days comes nearer the time.")
                        .font(.appCaption)
                        .foregroundStyle(Theme.textSecondary)
                }
            case let .loaded(.typical(typical, days, _)):
                TypicalWeatherView(typical: typical, days: days, calendar: destination.calendar)
            case .failed:
                HStack {
                    Text("Couldn't load the weather.")
                        .font(.appSubhead)
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                    Button("Try again") { attempt += 1 }
                        .font(.appLabel)
                        .foregroundStyle(Theme.accentText)
                }
                .frame(minHeight: 44)
            case .loading, nil:
                Text("Loading the weather…")
                    .font(.appSubhead)
                    .foregroundStyle(Theme.textTertiary)
                    .frame(minHeight: 44, alignment: .leading)
            }
        }
    }

    // MARK: Loading

    private func load() async {
        // Read the models here, on the main actor, before awaiting anything.
        let requests: [(id: UUID, latitude: Double, longitude: Double, plan: WeatherPlan, calendar: Calendar)] =
            destinations.compactMap { destination in
                guard let latitude = destination.latitude, let longitude = destination.longitude,
                      let plan = trip.weatherPlan(for: destination), plan != .past else { return nil }
                return (destination.uuid, latitude, longitude, plan, destination.calendar)
            }

        for request in requests {
            // Keep showing what's loaded while it refreshes; replace a failure with "Loading".
            switch states[request.id] {
            case .loaded: break
            default: states[request.id] = .loading
            }
        }
        // All places at once, each shown as soon as it arrives.
        await withTaskGroup(of: (UUID, LoadState?).self) { group in
            for request in requests {
                group.addTask {
                    do {
                        let weather = try await WeatherStore.shared.weather(
                            latitude: request.latitude, longitude: request.longitude,
                            plan: request.plan, calendar: request.calendar)
                        return (request.id, weather.map(LoadState.loaded))
                    } catch {
                        return (request.id, .failed)
                    }
                }
            }
            for await (id, state) in group where !Task.isCancelled {
                if let state { states[id] = state }
            }
        }
        if Task.isCancelled { return }
        if !requests.isEmpty, credit == nil {
            credit = await WeatherStore.shared.credit()
        }
    }
}

// MARK: - Credit

/// WeatherKit requires the Apple Weather mark and a link to its legal page next to its data.
private struct WeatherCreditRow: View {
    let credit: WeatherCredit
    @Environment(\.colorScheme) private var colorScheme

    private var markURL: URL? {
        colorScheme == .dark ? credit.darkMarkURL : credit.lightMarkURL
    }

    var body: some View {
        HStack {
            Group {
                if let markURL {
                    AsyncImage(url: markURL) { image in
                        image.resizable().scaledToFit()
                    } placeholder: {
                        wordmark
                    }
                    .frame(height: 13)
                } else {
                    wordmark
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Apple Weather")
            Spacer()
            Link("Data sources", destination: credit.legalPageURL)
                .font(.appCaption)
                .foregroundStyle(Theme.textSecondary)
        }
    }

    /// Stands in for the mark until it loads, or when it can't.
    private var wordmark: some View {
        HStack(spacing: 2) {
            Image(systemName: "apple.logo")
                .font(.system(size: 12))
            Text("Weather")
                .font(.appCaption)
        }
        .foregroundStyle(Theme.textSecondary)
    }
}

// MARK: - Forecast

/// One tile per trip day: the day, its symbol, the high and low, and the chance of rain.
/// Scrolls sideways when there are more days than fit.
private struct ForecastStrip: View {
    let days: [DailyWeather]
    let calendar: Calendar

    var body: some View {
        ViewThatFits(in: .horizontal) {
            tiles
            ScrollView(.horizontal, showsIndicators: false) { tiles }
        }
    }

    private var tiles: some View {
        HStack(spacing: Space.s) {
            ForEach(days, id: \.date) { day in
                ForecastDay(day: day, calendar: calendar)
            }
        }
    }
}

private struct ForecastDay: View {
    let day: DailyWeather
    let calendar: Calendar

    /// Below this the chance is left out, as in the Weather app.
    private var showsChance: Bool { day.precipitationChance >= 0.2 }

    private var isToday: Bool { calendar.isDateInToday(day.date) }

    private var label: String {
        isToday ? "Today"
                : day.date.formatted(Date.FormatStyle(timeZone: calendar.timeZone).weekday(.abbreviated).day())
    }

    var body: some View {
        VStack(spacing: 6) {
            Text(label)
                .font(.appCaption)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
            WeatherSymbol(name: day.symbolName)
                .font(.system(size: 22))
                .frame(height: 28)
            Text(WeatherFormat.temperature(day.highCelsius))
                .font(.appSubheadStrong)
                .foregroundStyle(Theme.textPrimary)
            Text(WeatherFormat.temperature(day.lowCelsius))
                .font(.appCaption)
                .foregroundStyle(Theme.textSecondary)
            HStack(spacing: 2) {
                Image(systemName: "drop.fill")
                    .font(.system(size: 9))
                Text(WeatherFormat.chance(day.precipitationChance))
            }
            .font(.inter(12, .semibold, relativeTo: .caption))
            .foregroundStyle(Theme.weatherRain)
            .opacity(showsChance ? 1 : 0)
        }
        .monospacedDigit()
        .frame(minWidth: 58, maxWidth: 84)
        .padding(.vertical, Space.s + 2)
        .padding(.horizontal, Space.xs)
        .background(Theme.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let dayName = isToday
            ? "Today"
            : day.date.formatted(Date.FormatStyle(timeZone: calendar.timeZone).weekday(.wide).month(.wide).day())
        var text = "\(dayName): high \(WeatherFormat.temperature(day.highCelsius)), "
            + "low \(WeatherFormat.temperature(day.lowCelsius))"
        if showsChance { text += ", \(WeatherFormat.chance(day.precipitationChance)) chance of rain" }
        return text
    }
}

/// A weather SF Symbol in the app's colors. Its layers are the cloud (or sun, or snowflake), then
/// the sun or rain or snow coming out of it, then rain again in "cloud.sun.rain".
private struct WeatherSymbol: View {
    let name: String

    private var isWet: Bool {
        ["rain", "drizzle", "snow", "sleet", "hail"].contains { name.contains($0) }
    }

    private var main: Color {
        if name.hasPrefix("sun.max") { return Theme.weatherSun }
        if name.hasPrefix("snowflake") { return Theme.weatherRain }
        return Theme.weatherCloud
    }

    private var second: Color {
        if name.contains("sun") { return Theme.weatherSun }
        return isWet ? Theme.weatherRain : Theme.weatherCloud
    }

    var body: some View {
        Image(systemName: name)
            .symbolRenderingMode(.palette)
            .foregroundStyle(main, second, Theme.weatherRain)
            .accessibilityHidden(true)
    }
}

// MARK: - Typical

/// What the destination is usually like on the trip's dates, until the forecast reaches them.
private struct TypicalWeatherView: View {
    let typical: TypicalWeather
    let days: [Date]
    let calendar: Calendar

    private var dates: String {
        guard let first = days.first, let last = days.last else { return "" }
        if first == last {
            return first.formatted(Date.FormatStyle(timeZone: calendar.timeZone).month(.abbreviated).day())
        }
        return (first..<last).formatted(Date.IntervalFormatStyle(timeZone: calendar.timeZone).month(.abbreviated).day())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text("Typical for \(dates)")
                .font(.appCaption)
                .foregroundStyle(Theme.textSecondary)
            Text(WeatherFormat.typicalTemperatures(typical))
                .font(.appBody)
                .foregroundStyle(Theme.textPrimary)
            Text(WeatherFormat.typicalWetDays(typical))
                .font(.appBody)
                .foregroundStyle(Theme.textPrimary)
        }
    }
}

/// What free users see where the weather goes: what Pro adds here, and a way to the paywall.
/// Fetches nothing.
struct TripWeatherProCard: View {
    let trip: Trip
    var onUnlock: () -> Void

    private var title: String {
        let places = trip.locatedDestinations
        return places.count == 1 ? "Weather in \(places[0].name)" : "Weather"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack {
                Text(title)
                    .font(.appHeadline)
                    .foregroundStyle(Theme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("Pro")
                    .font(.appCaption)
                    .foregroundStyle(Theme.accentText)
                    .padding(.horizontal, Space.s)
                    .padding(.vertical, Space.xs)
                    .background(Theme.accentSoft, in: Capsule())
            }
            Text("See the forecast for your trip, and get clothes picked for the weather.")
                .font(.appSubhead)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onUnlock) {
                HStack(spacing: Space.xs + 2) {
                    Image(systemName: "sparkles")
                    Text("Get Pro")
                }
            }
            .buttonStyle(SoftButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: CardRowMetrics.contentInset)
    }
}
