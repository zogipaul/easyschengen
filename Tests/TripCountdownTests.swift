import XCTest

final class TripCountdownTests: XCTestCase {
    private let october = trip("2026-10-10", "2026-10-12", .italy)
    private let december = trip("2026-12-01", "2026-12-03")

    private func countdown(on day: String) -> TripCountdown? {
        TripCountdown(trips: [december, october], on: CalendarDay(day))
    }

    func testNothingToCountDownTo() {
        XCTAssertNil(TripCountdown(trips: [], on: CalendarDay("2026-10-01")))
        XCTAssertNil(countdown(on: "2026-12-04"))
    }

    func testCountsDaysUntilTheNearestTrip() {
        let next = countdown(on: "2026-10-01")
        XCTAssertEqual(next?.trip, october)
        XCTAssertEqual(next?.isCurrent, false)
        XCTAssertEqual(next?.days, 9)
        XCTAssertEqual(countdown(on: "2026-10-09")?.days, 1)
    }

    func testCountsRemainingDaysIncludingTodayDuringTheTrip() {
        for (day, remaining) in [("2026-10-10", 3), ("2026-10-11", 2), ("2026-10-12", 1)] {
            let current = countdown(on: day)
            XCTAssertEqual(current?.trip, october, day)
            XCTAssertEqual(current?.isCurrent, true, day)
            XCTAssertEqual(current?.days, remaining, day)
        }
    }

    func testSwitchesToTheFollowingTripTheDayAfterExit() {
        let next = countdown(on: "2026-10-13")
        XCTAssertEqual(next?.trip, december)
        XCTAssertEqual(next?.isCurrent, false)
        XCTAssertEqual(next?.days, 49)
    }

    // Includes both daylight saving changes and a zone whose clocks skip midnight itself.
    func testRefreshesWhenTheNextLocalDayStarts() {
        for (zone, day) in [
            ("Europe/Vienna", "2026-10-25"), ("Europe/Vienna", "2026-03-29"),
            ("America/New_York", "2026-12-31"), ("Africa/Cairo", "2026-04-23")
        ] {
            let calendar = Calendar.testing(zone)
            let evening = date(day, in: calendar).addingTimeInterval(20 * 60 * 60)
            let nextDay = calendar.dateInterval(of: .day, for: evening)!.end
            XCTAssertEqual(TripCountdown.nextRefresh(after: evening, calendar: calendar), nextDay, "\(zone) \(day)")
            XCTAssertGreaterThan(TripCountdown.nextRefresh(after: nextDay, calendar: calendar), nextDay)
        }
    }
}
