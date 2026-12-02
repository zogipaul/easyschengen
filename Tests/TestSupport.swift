import Foundation

extension Calendar {
    static func testing(_ zone: String = "Europe/Vienna") -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }
}

extension CalendarDay {
    /// "2026-10-25"
    init(_ text: String) {
        self = try! JSONDecoder().decode(CalendarDay.self, from: Data("\"\(text)\"".utf8))
    }
}

/// Midnight of `text` (yyyy-MM-dd) in `calendar`.
func date(_ text: String, in calendar: Calendar = .testing()) -> Date {
    CalendarDay(text).date(in: calendar)
}

func trip(_ start: String, _ end: String, _ countries: SchengenCountry...) -> Trip {
    Trip(start: CalendarDay(start), end: CalendarDay(end), countries: countries)
}
