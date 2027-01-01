import Foundation

enum SharedCalendarStore {
    static let appGroup = "group.com.sid.ForexCalendar"
    private static let feedURL = URL(string: "https://nfs.faireconomy.media/ff_calendar_thisweek.json")!
    private static let eventsKey = "cachedUSDHighImpactEvents"
    private static let allEventsKey = "cachedAllWeeklyEvents"
    private static let updatedKey = "cachedUSDHighImpactUpdatedAt"
    private static let preferencesKey = "calendarPreferences"

    static func save(_ events: [CalendarEvent]) throws {
        guard let defaults = UserDefaults(suiteName: appGroup) else {
            throw StoreError.appGroupUnavailable
        }
        defaults.set(try JSONEncoder().encode(events), forKey: eventsKey)
        defaults.set(Date(), forKey: updatedKey)
    }

    static func load() -> [CalendarEvent] {
        guard let data = UserDefaults(suiteName: appGroup)?.data(forKey: eventsKey) else { return [] }
        return (try? JSONDecoder().decode([CalendarEvent].self, from: data)) ?? []
    }

    static func cachedEvents(preferences: CalendarPreferences) -> [CalendarEvent] {
        let source = loadAll().isEmpty ? load() : loadAll()
        return filtered(source, preferences: preferences)
    }

    static func fetch(preferences: CalendarPreferences) async throws -> [CalendarEvent] {
        var lastResponse: HTTPURLResponse?

        for attempt in 0..<2 {
            let (data, response) = try await URLSession.shared.data(from: feedURL)
            guard let http = response as? HTTPURLResponse else {
                throw FeedError.badResponse
            }
            lastResponse = http

            if http.statusCode == 429, attempt == 0 {
                let retryAfter = TimeInterval(http.value(forHTTPHeaderField: "Retry-After") ?? "") ?? 8
                try await Task.sleep(for: .seconds(min(max(retryAfter, 3), 15)))
                continue
            }
            guard 200..<300 ~= http.statusCode else {
                throw http.statusCode == 429 ? FeedError.rateLimited : FeedError.badResponse
            }

            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let allEvents = try decoder.decode([CalendarEvent].self, from: data)
            try saveAll(allEvents)
            return filtered(allEvents, preferences: preferences)
        }

        throw lastResponse?.statusCode == 429 ? FeedError.rateLimited : FeedError.badResponse
    }

    static var lastUpdated: Date? {
        UserDefaults(suiteName: appGroup)?.object(forKey: updatedKey) as? Date
    }

    private static func saveAll(_ events: [CalendarEvent]) throws {
        guard let defaults = UserDefaults(suiteName: appGroup) else {
            throw StoreError.appGroupUnavailable
        }
        defaults.set(try JSONEncoder().encode(events), forKey: allEventsKey)
    }

    private static func loadAll() -> [CalendarEvent] {
        guard let data = UserDefaults(suiteName: appGroup)?.data(forKey: allEventsKey) else { return [] }
        return (try? JSONDecoder().decode([CalendarEvent].self, from: data)) ?? []
    }

    private static func filtered(_ events: [CalendarEvent], preferences: CalendarPreferences) -> [CalendarEvent] {
        events
            .filter { event in
                preferences.countries.contains(event.country.uppercased()) &&
                preferences.includesImpact(event.impact)
            }
            .sorted { $0.date < $1.date }
    }

    static func savePreferences(_ preferences: CalendarPreferences) throws {
        guard let defaults = UserDefaults(suiteName: appGroup) else {
            throw StoreError.appGroupUnavailable
        }
        defaults.set(try JSONEncoder().encode(preferences), forKey: preferencesKey)
    }

    static func loadPreferences() -> CalendarPreferences {
        guard
            let data = UserDefaults(suiteName: appGroup)?.data(forKey: preferencesKey),
            let preferences = try? JSONDecoder().decode(CalendarPreferences.self, from: data)
        else { return .default }
        return preferences
    }

    enum StoreError: LocalizedError {
        case appGroupUnavailable
        var errorDescription: String? { "App Group is unavailable. Check Signing & Capabilities." }
    }

    enum FeedError: LocalizedError {
        case badResponse
        case rateLimited

        var errorDescription: String? {
            switch self {
            case .badResponse:
                "Fair Economy returned an invalid response."
            case .rateLimited:
                "Fair Economy is temporarily limiting requests. Please try again shortly."
            }
        }
    }
}

struct CalendarPreferences: Codable, Equatable {
    var countries: Set<String>
    var impacts: Set<String>

    static let supportedCountries = ["USD", "EUR", "GBP", "JPY", "CAD", "AUD", "NZD", "CHF"]
    static let supportedImpacts = ["High", "Medium", "Low", "Non-Economic"]
    static let `default` = CalendarPreferences(countries: ["USD"], impacts: ["High"])

    var widgetTitle: String {
        countries.count == 1 ? "\(countries.first!) ECONOMIC CALENDAR" : "ECONOMIC CALENDAR"
    }

    func includesImpact(_ impact: String) -> Bool {
        if impacts.contains(where: { $0.caseInsensitiveCompare(impact) == .orderedSame }) {
            return true
        }
        return impacts.contains("Non-Economic") &&
            (impact.caseInsensitiveCompare("Holiday") == .orderedSame ||
             impact.caseInsensitiveCompare("Non-Economic") == .orderedSame)
    }
}
