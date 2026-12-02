import XCTest

final class CalendarStayContextTests: XCTestCase {
    private let calendar = Calendar.testing()
    private let history = [
        trip("2026-01-11", "2026-01-29"),
        trip("2026-03-12", "2026-04-02"),
        trip("2026-05-03", "2026-06-12"),
        trip("2026-06-20", "2026-06-26"),
        trip("2026-08-11", "2026-08-30")
    ]
    private let planned = trip("2026-09-17", "2026-10-08")

    private func calculator(_ trips: [Trip]) -> SchengenCalculator {
        SchengenCalculator(trips: trips, calendar: calendar)
    }

    func testPlannedTripDefinesEntryAndLatestExit() {
        let calculator = calculator(history + [planned])
        let context = calculator.calendarStayContext(on: date("2026-09-15"))
        XCTAssertEqual(context.trip?.id, planned.id)
        XCTAssertEqual(context.entryDate, date("2026-09-17"))
        XCTAssertEqual(context.latestExitDate, date("2026-10-08"))
        XCTAssertEqual(calculator.calendarStayContext(on: date("2026-09-16")), context)
        XCTAssertEqual(calculator.latestPossibleExit(from: date("2026-09-17"), excluding: planned.id), context.latestExitDate)
    }

    func testHomeForecastStartsTodayInsteadOfAtThePlannedTrip() {
        let calculator = calculator(history + [planned])
        XCTAssertEqual(calculator.summary(on: date("2026-09-15")).lastContinuousDay, date("2026-10-06"))
        XCTAssertEqual(calculator.summary(on: date("2026-09-16")).lastContinuousDay, date("2026-10-07"))
    }

    func testOnlyTheLatestExitDayIsMarked() {
        let calculator = calculator(history + [planned])
        let exit = date("2026-10-08")
        XCTAssertTrue(calculator.evaluation(for: exit, lastContinuousDay: exit).isLastContinuousDay)
        XCTAssertFalse(calculator.evaluation(for: date("2026-10-06"), lastContinuousDay: exit).isLastContinuousDay)
    }

    func testCurrentTripWinsOverLaterTripInAnyInputOrder() {
        let later = trip("2026-12-01", "2026-12-03")
        let calculator = calculator([later, planned] + history.reversed())
        for day in ["2026-09-17", "2026-09-25", "2026-10-08"] {
            let current = calculator.calendarStayContext(on: date(day))
            XCTAssertEqual(current.trip?.id, planned.id, day)
            XCTAssertEqual(current.latestExitDate, date("2026-10-08"), day)
        }
        XCTAssertEqual(calculator.calendarStayContext(on: date("2026-10-09")).trip?.id, later.id)
    }

    func testContextReturnsToTodayOnceAllTripsEnded() {
        let blocked = calculator(history + [planned]).calendarStayContext(on: date("2026-10-09"))
        XCTAssertNil(blocked.trip)
        XCTAssertEqual(blocked.entryDate, date("2026-10-09"))
        XCTAssertNil(blocked.latestExitDate)
    }

    func testTripWithoutAnyAllowanceHasNoLatestExit() {
        let unavailableTrip = trip("2026-10-09", "2026-10-10")
        let context = calculator(history + [planned, unavailableTrip]).calendarStayContext(on: date("2026-10-09"))
        XCTAssertEqual(context.trip?.id, unavailableTrip.id)
        XCTAssertNil(context.latestExitDate)
    }

    func testFallbackWithoutUpcomingTripWorksAcrossDaylightSaving() {
        for (trips, exit) in [([], "2026-12-13"), (history, "2026-10-06")] {
            let fallback = calculator(trips).calendarStayContext(on: date("2026-09-15"))
            XCTAssertNil(fallback.trip)
            XCTAssertEqual(fallback.entryDate, date("2026-09-15"))
            XCTAssertEqual(fallback.latestExitDate, date(exit))
        }
    }
}
