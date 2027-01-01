import Foundation
import WidgetKit

@MainActor
final class CalendarViewModel: ObservableObject {
    @Published private(set) var events = SharedCalendarStore.load()
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?
    @Published private(set) var preferences = SharedCalendarStore.loadPreferences()

    private var refreshGeneration = 0

    func syncFromSharedStore() {
        guard !isLoading else { return }

        let storedPreferences = SharedCalendarStore.loadPreferences()
        let storedEvents = SharedCalendarStore.load()
        if storedPreferences != preferences || storedEvents != events {
            preferences = storedPreferences
            events = storedEvents
        }
    }

    func refresh() async {
        guard !isLoading else { return }
        refreshGeneration += 1
        let generation = refreshGeneration
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let requestedPreferences = preferences
            let filtered = try await SharedCalendarStore.fetch(preferences: requestedPreferences)
            guard generation == refreshGeneration, preferences == requestedPreferences else { return }
            try SharedCalendarStore.save(filtered)
            events = filtered
            WidgetCenter.shared.reloadTimelines(ofKind: "ForexCalendarWidget")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func applyPreferences(countries: Set<String>, impacts: Set<String>) async {
        guard !countries.isEmpty, !impacts.isEmpty else { return }
        let updated = CalendarPreferences(countries: countries, impacts: impacts)
        do {
            try SharedCalendarStore.savePreferences(updated)
            preferences = updated

            // Re-filter the complete local week immediately. This keeps filter
            // changes working even when the feed is temporarily rate limited.
            let pruned = SharedCalendarStore.cachedEvents(preferences: updated)
            try SharedCalendarStore.save(pruned)
            events = pruned
            WidgetCenter.shared.reloadTimelines(ofKind: "ForexCalendarWidget")

            // Invalidate any request that started with the previous settings,
            // then always fetch once with the newly applied preferences.
            refreshGeneration += 1
            let generation = refreshGeneration
            isLoading = true
            defer { isLoading = false }

            let filtered = try await SharedCalendarStore.fetch(preferences: updated)
            guard generation == refreshGeneration, preferences == updated else { return }
            try SharedCalendarStore.save(filtered)
            events = filtered
            WidgetCenter.shared.reloadTimelines(ofKind: "ForexCalendarWidget")
        } catch {
            errorMessage = error.localizedDescription
            WidgetCenter.shared.reloadTimelines(ofKind: "ForexCalendarWidget")
        }
    }

    private func matches(_ event: CalendarEvent, preferences: CalendarPreferences) -> Bool {
        preferences.countries.contains(event.country.uppercased()) &&
        preferences.includesImpact(event.impact)
    }
}
