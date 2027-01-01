import SwiftUI
import WidgetKit

struct CalendarEntry: TimelineEntry {
    let date: Date
    let events: [CalendarEvent]
    let lastUpdated: Date?
}

struct CalendarProvider: TimelineProvider {
    func placeholder(in context: Context) -> CalendarEntry {
        CalendarEntry(date: .now, events: [.preview], lastUpdated: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (CalendarEntry) -> Void) {
        completion(CalendarEntry(date: .now, events: SharedCalendarStore.load(), lastUpdated: SharedCalendarStore.lastUpdated))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CalendarEntry>) -> Void) {
        Task {
            let now = Date.now
            let preferences = SharedCalendarStore.loadPreferences()
            let cached = SharedCalendarStore.cachedEvents(preferences: preferences)

            // A very recent cache write usually comes from an App filter
            // change. Present it immediately instead of waiting for another
            // network request, then refresh normally on the next timeline.
            if let updated = SharedCalendarStore.lastUpdated,
               now.timeIntervalSince(updated) < 30 {
                let entry = CalendarEntry(date: now, events: cached, lastUpdated: updated)
                completion(Timeline(entries: [entry], policy: .after(now.addingTimeInterval(60))))
                return
            }

            let events: [CalendarEvent]

            do {
                var currentPreferences = preferences
                var downloaded = try await SharedCalendarStore.fetch(preferences: currentPreferences)

                // Settings may change while this network request is running.
                // Never let an older filtered response overwrite the new cache.
                let latestPreferences = SharedCalendarStore.loadPreferences()
                if latestPreferences != currentPreferences {
                    currentPreferences = latestPreferences
                    downloaded = try await SharedCalendarStore.fetch(preferences: currentPreferences)
                }

                try SharedCalendarStore.save(downloaded)
                events = downloaded
            } catch {
                events = SharedCalendarStore.cachedEvents(
                    preferences: SharedCalendarStore.loadPreferences()
                )
            }

            let entry = CalendarEntry(date: now, events: events, lastUpdated: SharedCalendarStore.lastUpdated)
            completion(Timeline(
                entries: [entry],
                policy: .after(nextRefreshDate(after: now, events: events))
            ))
        }
    }

    private func nextRefreshDate(after now: Date, events: [CalendarEvent]) -> Date {
        let frequentInterval: TimeInterval = 5 * 60
        let normalInterval: TimeInterval = 60 * 60
        let eventWindow: TimeInterval = 15 * 60

        if events.contains(where: { abs($0.date.timeIntervalSince(now)) <= eventWindow }) {
            return now.addingTimeInterval(frequentInterval)
        }

        if let nextEvent = events.first(where: { $0.date > now }) {
            let windowStart = nextEvent.date.addingTimeInterval(-eventWindow)
            if windowStart > now {
                return min(now.addingTimeInterval(normalInterval), windowStart)
            }
        }

        return now.addingTimeInterval(normalInterval)
    }
}

struct ForexCalendarWidgetView: View {
    let entry: CalendarEntry

    @Environment(\.widgetFamily) private var family

    private var preferences: CalendarPreferences {
        SharedCalendarStore.loadPreferences()
    }

    private var weeklyEvents: [CalendarEvent] {
        entry.events.sorted { $0.date < $1.date }
    }

    private var visibleEvents: [CalendarEvent] {
        guard family == .systemMedium else { return weeklyEvents }
        var forexCalendar = Calendar(identifier: .gregorian)
        forexCalendar.timeZone = TimeZone(identifier: "America/New_York")!
        let startOfToday = forexCalendar.startOfDay(for: entry.date)
        return weeklyEvents.filter { $0.date >= startOfToday }
    }

    private var displayedEvents: [CalendarEvent] {
        Array(visibleEvents.prefix(family == .systemLarge ? 10 : 6))
    }

    private var remainingCount: Int {
        max(0, visibleEvents.count - displayedEvents.count)
    }

    var body: some View {
        if family == .systemLarge {
            largeLayout
                .padding(16)
        } else {
            mediumLayout
                .padding(.horizontal, 14)
                .padding(.top, 13)
                .padding(.bottom, 10)
        }
    }

    private var header: some View {
        HStack {
            Label(preferences.widgetTitle, systemImage: "chart.line.uptrend.xyaxis")
                .font(.caption2.weight(.bold))
            Spacer()
            if remainingCount > 0 {
                Text("+\(remainingCount)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            if let updated = entry.lastUpdated {
                Text(updated, style: .time).font(.caption2).foregroundStyle(.secondary)
            }
        }
    }

    private var mediumLayout: some View {
        VStack(alignment: .leading, spacing: 3) {
            header
            Divider()
                .padding(.bottom, 3)
            if displayedEvents.isEmpty {
                emptyState
            } else {
                ForEach(displayedEvents) { event in
                    mediumEventRow(event)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetSurface()
    }

    private var largeLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            Divider()
            if displayedEvents.isEmpty {
                emptyState
            } else {
                largeGroupedList
                Spacer(minLength: 0)
            }
        }
        .widgetSurface()
    }

    private var emptyState: some View {
        VStack {
            Spacer()
            Text("Open Forex Calendar to refresh this week's events.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
    }

    private func mediumEventRow(_ event: CalendarEvent) -> some View {
        HStack(alignment: .center, spacing: 6) {
            Text(event.date, format: .dateTime.weekday(.abbreviated).hour().minute())
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .frame(width: 64, alignment: .leading)
            Circle().fill(event.impactColor).frame(width: 6, height: 6)
            Text(eventLabel(event))
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .layoutPriority(1)
            values(for: event, size: 8)
                .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.vertical, 2)
    }

    private var largeGroupedList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(displayedEvents.enumerated()), id: \.element.id) { index, event in
                if index == 0 || !Calendar.current.isDate(event.date, inSameDayAs: displayedEvents[index - 1].date) {
                    Text(event.date, format: .dateTime.weekday(.wide).month(.abbreviated).day())
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                        .padding(.top, index == 0 ? 0 : 7)
                        .padding(.bottom, 2)
                }

                HStack(alignment: .top, spacing: 8) {
                    Text(event.date, format: .dateTime.hour().minute())
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .frame(width: 48, alignment: .leading)
                    Circle().fill(event.impactColor).frame(width: 6, height: 6).padding(.top, 3)
                    Text(eventLabel(event))
                        .font(.system(size: 11, weight: .semibold))
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    values(for: event, size: 9)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .padding(.vertical, 3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func values(for event: CalendarEvent, size: CGFloat) -> some View {
        let actual = event.actual ?? (event.date <= entry.date ? "✓" : "—")
        return Text("A \(actual)  F \(event.forecast ?? "—")  P \(event.previous ?? "—")")
            .font(.system(size: size, design: .monospaced))
            .foregroundStyle(.secondary)
            .lineLimit(1)
    }

    private func eventLabel(_ event: CalendarEvent) -> String {
        preferences.countries.count > 1 ? "\(event.country.uppercased())  \(event.title)" : event.title
    }

}

struct ForexCalendarWidget: Widget {
    let kind = "ForexCalendarWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: CalendarProvider()) { entry in
            ForexCalendarWidgetView(entry: entry)
        }
        .configurationDisplayName("Forex Calendar")
        .description("This week's USD high-impact economic events.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

private extension View {
    @ViewBuilder
    func widgetSurface() -> some View {
        if #available(macOS 14.0, *) {
            containerBackground(.fill.tertiary, for: .widget)
        } else {
            background(Color(nsColor: .windowBackgroundColor))
        }
    }
}

private extension CalendarEvent {
    static let preview = CalendarEvent(title: "Core CPI m/m", country: "USD", date: .now.addingTimeInterval(1800), impact: "High", forecast: "0.3%", previous: "0.2%", actual: nil)
}
