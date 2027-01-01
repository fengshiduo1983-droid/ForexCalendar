# Forex Calendar for macOS

A native SwiftUI economic calendar for macOS with Medium and Large desktop widgets. It reads the public weekly calendar feed from [Forex Factory](https://nfs.faireconomy.media/ff_calendar_thisweek.json), filters events by currency and impact, and shares cached data with its WidgetKit extension.

## Requirements

- macOS 13 Ventura or later
- Xcode 15 or later
- Intel (`x86_64`) and Apple silicon (`arm64`)

## Build and run

1. Open `ForexCalendar.xcodeproj` in Xcode.
2. Set signing for both the **ForexCalendar** and **ForexCalendarWidget** targets.
3. Use unique bundle identifiers and an App Group registered to your developer account. Update the App Group in both files under `Config/` and in `Shared/SharedCalendarStore.swift`.
4. Select the **ForexCalendar** scheme and **My Mac**, then build and run.
5. Refresh the calendar in the app. Add the Medium or Large **Forex Calendar** widget from the macOS widget gallery.

Xcode's standard macOS architectures produce a universal app for Intel and Apple silicon. The project deployment target is macOS 13.0.

## Data and privacy

The app downloads the current week's public calendar JSON feed. It stores preferences and cached events in an App Group shared by the app and widget. No account or API key is required.

## License

No license has been specified. All rights are reserved by default; contact the author before reusing or redistributing this project.
