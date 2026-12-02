import Foundation

/// What the Home Screen widget shows: the current trip, otherwise the next one.
struct TripCountdown: Hashable {
    let trip: Trip
    let isCurrent: Bool
    /// Days until entry, or days left including today while the trip is in progress.
    let days: Int

    init?(trips: [Trip], on today: CalendarDay) {
        guard let trip = trips.filter({ $0.end >= today }).min(by: { $0.start < $1.start }) else { return nil }
        self.trip = trip
        isCurrent = trip.status(on: today) == .current
        days = isCurrent ? today.days(to: trip.end) + 1 : today.days(to: trip.start)
    }

    /// The countdown changes at the next local midnight.
    static func nextRefresh(after date: Date, calendar: Calendar = .schengen) -> Date {
        calendar.nextDate(
            after: date,
            matching: DateComponents(hour: 0, minute: 0),
            matchingPolicy: .nextTime
        ) ?? date.addingTimeInterval(60 * 60)
    }
}
