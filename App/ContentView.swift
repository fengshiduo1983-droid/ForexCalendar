import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: CalendarViewModel
    @State private var showingSettings = false

    var body: some View {
        NavigationStack {
            Group {
                if model.events.isEmpty && !model.isLoading {
                    VStack(spacing: 10) {
                        Image(systemName: "calendar.badge.exclamationmark")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                        Text("No Matching Events")
                            .font(.headline)
                        Text(model.errorMessage ?? "Refresh this week's calendar or change the filters.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(groupedEvents, id: \.date) { group in
                            Section {
                                ForEach(group.events) { event in
                                    eventRow(event)
                                }
                            } header: {
                                Text(group.date, format: .dateTime.weekday(.wide).month(.wide).day())
                                    .font(.headline.weight(.semibold))
                            }
                        }
                    }
                }
            }
            .navigationTitle("Forex Calendar")
            .toolbar {
                Button { showingSettings = true } label: {
                    Label("Settings", systemImage: "slider.horizontal.3")
                }
                Button { Task { await model.refresh() } } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(model.isLoading)
            }
            .overlay { if model.isLoading { ProgressView() } }
        }
        .frame(minWidth: 720, minHeight: 360)
        .sheet(isPresented: $showingSettings) {
            CalendarSettingsView(preferences: model.preferences) { countries, impacts in
                Task { await model.applyPreferences(countries: countries, impacts: impacts) }
            }
        }
        .onReceive(Timer.publish(every: 3, on: .main, in: .common).autoconnect()) { _ in
            model.syncFromSharedStore()
        }
    }

    private var groupedEvents: [(date: Date, events: [CalendarEvent])] {
        let calendar = Calendar.current
        return Dictionary(grouping: model.events) { calendar.startOfDay(for: $0.date) }
            .map { (date: $0.key, events: $0.value.sorted { $0.date < $1.date }) }
            .sorted { $0.date < $1.date }
    }

    private func eventRow(_ event: CalendarEvent) -> some View {
        HStack(spacing: 12) {
            Text(event.date, format: .dateTime.hour().minute())
                .font(.system(.body, design: .monospaced).weight(.semibold))
                .frame(width: 145, alignment: .leading)
            Circle()
                .fill(event.impactColor)
                .frame(width: 7, height: 7)
            HStack(spacing: 7) {
                if model.preferences.countries.count > 1 {
                    Text(event.country.uppercased())
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                Text(event.title).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            metric("A", actualDisplayValue(for: event))
            metric("F", event.forecast)
            metric("P", event.previous)
        }
        .padding(.vertical, 8)
    }

    private func metric(_ label: String, _ value: String?) -> some View {
        Text("\(label) \(value ?? "—")")
            .font(.callout.monospaced())
            .foregroundStyle(.secondary)
            .frame(width: 92, alignment: .leading)
    }

    private func actualDisplayValue(for event: CalendarEvent) -> String? {
        event.actual ?? (event.date <= Date.now ? "✓" : nil)
    }

}

private struct CalendarSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var countries: Set<String>
    @State private var impacts: Set<String>
    let onApply: (Set<String>, Set<String>) -> Void

    init(preferences: CalendarPreferences, onApply: @escaping (Set<String>, Set<String>) -> Void) {
        _countries = State(initialValue: preferences.countries)
        _impacts = State(initialValue: preferences.impacts)
        self.onApply = onApply
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Calendar Filters").font(.title2.weight(.semibold))

            GroupBox("Currencies") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 4), spacing: 10) {
                    ForEach(CalendarPreferences.supportedCountries, id: \.self) { country in
                        Toggle(country, isOn: selectionBinding(country, in: $countries))
                            .toggleStyle(.checkbox)
                    }
                }
                .padding(8)
            }

            GroupBox("Impact") {
                HStack(spacing: 28) {
                    ForEach(CalendarPreferences.supportedImpacts, id: \.self) { impact in
                        Toggle(impact, isOn: selectionBinding(impact, in: $impacts))
                            .toggleStyle(.checkbox)
                    }
                }
                .padding(8)
            }

            Text("At least one currency and one impact level must remain selected.")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Apply & Refresh") {
                    onApply(countries, impacts)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 480)
    }

    private func selectionBinding(_ value: String, in selection: Binding<Set<String>>) -> Binding<Bool> {
        Binding(
            get: { selection.wrappedValue.contains(value) },
            set: { enabled in
                if enabled {
                    selection.wrappedValue.insert(value)
                } else if selection.wrappedValue.count > 1 {
                    selection.wrappedValue.remove(value)
                }
            }
        )
    }
}
