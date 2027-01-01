import Foundation
import SwiftUI

struct CalendarEvent: Codable, Identifiable, Hashable {
    let title: String
    let country: String
    let date: Date
    let impact: String
    let forecast: String?
    let previous: String?
    let actual: String?

    var id: String { "\(date.timeIntervalSince1970)-\(title)" }

    enum CodingKeys: String, CodingKey {
        case title, country, date, impact, forecast, previous, actual
    }
}

extension CalendarEvent {
    var impactColor: Color {
        switch impact.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "high": return .red
        case "medium": return .orange
        case "low": return .yellow
        default: return .gray // Holidays, non-economic events, and unknown levels.
        }
    }
}
