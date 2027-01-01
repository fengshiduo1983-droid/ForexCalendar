import SwiftUI

@main
struct ForexCalendarApp: App {
    @StateObject private var model = CalendarViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .task { await model.refresh() }
        }
    }
}
