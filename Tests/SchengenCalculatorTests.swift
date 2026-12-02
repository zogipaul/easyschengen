import XCTest

final class SchengenCalculatorTests: XCTestCase {
    private let zones = ["Europe/Vienna", "America/New_York", "Asia/Kathmandu", "Pacific/Auckland"]

    /// Runs `body` in every zone with a helper for days relative to 1 February 2024.
    private func inEveryZone(_ body: (Calendar, (Int) -> Date) -> Void) {
        for zone in zones {
            let calendar = Calendar.testing(zone)
            let base = calendar.date(from: DateComponents(year: 2024, month: 2, day: 1))!
            XCTContext.runActivity(named: zone) { _ in
                body(calendar) { calendar.date(byAdding: .day, value: $0, to: base)! }
            }
        }
    }

    // Compare the optimized range engine with an independent, enumerated-day oracle.
    // The generator is seeded, so a failure is reproducible.
    func testMatchesDayByDayOracleForRandomTrips() {
        var seed: UInt64 = 20261025
        func random(_ upper: Int) -> Int {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Int((seed >> 32) % UInt64(upper))
        }
        inEveryZone { calendar, date in
            func lastAllowed(_ start: Int, _ days: Set<Int>) -> Date? {
                var extra = Set<Int>()
                var last: Int?
                for day in start...(start + 90) {
                    extra.insert(day)
                    if days.union(extra).filter({ $0 >= day - 179 && $0 <= day }).count > 90 { break }
                    last = day
                }
                return last.map(date)
            }
            for _ in 0..<40 {
                let ranges = (0..<random(25)).map { _ -> ClosedRange<Int> in
                    let start = random(1100) - 700
                    return start...(start + random(120))
                }
                let trips = ranges.map { Trip(startDate: date($0.lowerBound), endDate: date($0.upperBound), calendar: calendar) }
                let days = Set(ranges.flatMap { Array($0) })
                let calculator = SchengenCalculator(trips: trips, calendar: calendar)
                for offset in [-500, -180, -179, -1, 0, 58, 59, 60, 90, 179, 180, 260, 300, 400, 500] {
                    let used = days.filter { $0 >= offset - 179 && $0 <= offset }.count
                    let last = lastAllowed(offset, days)
                    let evaluation = calculator.evaluation(for: date(offset).addingTimeInterval(3600), lastContinuousDay: last)
                    XCTAssertEqual(evaluation.usedDays, used)
                    XCTAssertEqual(evaluation.isTripDay, days.contains(offset))
                    XCTAssertEqual(evaluation.canBeSchengenDay, used + (days.contains(offset) ? 0 : 1) <= 90)
                    XCTAssertEqual(evaluation.remainingDays, max(0, 90 - used))
                    let summary = calculator.summary(on: date(offset))
                    XCTAssertEqual(summary.usedToday, used)
                    XCTAssertEqual(summary.lastContinuousDay, last)
                    let searchStart = max(offset, (ranges.map(\.upperBound).max() ?? (offset - 1)) + 1)
                    let next = (searchStart..<(searchStart + 370)).first { candidate in
                        days.union([candidate]).filter { $0 >= candidate - 179 && $0 <= candidate }.count <= 90
                    }
                    XCTAssertEqual(summary.nextPossibleEntryDate, next.map(date))
                    if let first = trips.first {
                        let excludedDays = Set(ranges.dropFirst().flatMap { Array($0) })
                        XCTAssertEqual(calculator.latestPossibleExit(from: date(offset), excluding: first.id), lastAllowed(offset, excludedDays))
                    }
                }
            }
        }
    }

    func testNinetyDaysAreFullAndFreeUpAfter180Days() {
        inEveryZone { calendar, date in
            let ninety = Trip(startDate: date(0), endDate: date(89), calendar: calendar)
            let full = SchengenCalculator(trips: [ninety, ninety], calendar: calendar)
            XCTAssertEqual(full.evaluation(for: date(89), lastContinuousDay: nil).usedDays, 90)
            XCTAssertNil(full.lastContinuousStayDay(from: date(90)))
            XCTAssertEqual(full.lastContinuousStayDay(from: date(180)), date(269))
        }
    }

    func testMonthGridCoversLeapFebruaryInFullWeeks() {
        inEveryZone { calendar, date in
            let month = SchengenCalculator(trips: [], calendar: calendar).monthDates(containing: date(28))
            XCTAssertEqual(month.count % 7, 0)
            XCTAssertEqual(month.compactMap { $0 }.count, 29)
        }
    }

    // Long imports must use bounded memory and retain inclusive counts.
    func testCenturyLongStays() {
        inEveryZone { calendar, date in
            let long = SchengenCalculator(trips: [Trip(startDate: date(-36500), endDate: date(0), calendar: calendar)], calendar: calendar)
            XCTAssertEqual(long.summary(on: date(0)).usedToday, 180)
            XCTAssertEqual(long.summary(on: date(180)).availableToday, 90)
            let expired = SchengenCalculator(trips: [Trip(startDate: date(-36500), endDate: date(-200), calendar: calendar)], calendar: calendar)
            for offset in -24...0 {
                let expected = max(0, -200 - (offset - 179) + 1)
                XCTAssertEqual(expired.evaluation(for: date(offset), lastContinuousDay: nil).usedDays, expected)
            }
        }
    }

    // MARK: Later trips
    // Regression: the editor accepted 50 days before an already planned 60-day trip
    // and reported that everything fits, although the later trip then reached 110 days.

    private func laterTrip(pushedBy candidate: Trip, trips: [Trip]) -> Trip? {
        SchengenCalculator(trips: trips, calendar: .testing()).laterTripPushedOverLimit(by: candidate)
    }

    func testEarlierTripPushesPlannedTripOverLimit() {
        let planned = trip("2027-04-01", "2027-05-30")
        XCTAssertEqual(laterTrip(pushedBy: trip("2027-02-01", "2027-03-22"), trips: [planned]), planned)
    }

    func testEarlierTripMayFillTheLimitExactly() {
        let planned = trip("2027-04-01", "2027-05-30") // 60 days
        XCTAssertNil(laterTrip(pushedBy: trip("2027-02-01", "2027-03-02"), trips: [planned])) // 30 days
        XCTAssertEqual(laterTrip(pushedBy: trip("2027-02-01", "2027-03-03"), trips: [planned]), planned)
    }

    func testExitDayCountsFor180Days() {
        let candidate = trip("2027-01-01", "2027-01-01")
        let last = candidate.end.adding(days: 179)
        let inside = Trip(start: last.adding(days: -89), end: last)
        let outside = Trip(start: last.adding(days: -88), end: last.adding(days: 1))
        XCTAssertEqual(laterTrip(pushedBy: candidate, trips: [inside]), inside)
        XCTAssertNil(laterTrip(pushedBy: candidate, trips: [outside]))
    }

    func testEditedTripIsNotCountedTwice() {
        let planned = trip("2027-04-01", "2027-05-30")
        var edited = trip("2027-02-01", "2027-03-22")
        let trips = [edited, planned]
        XCTAssertEqual(laterTrip(pushedBy: edited, trips: trips), planned)
        edited.end = CalendarDay("2027-03-02")
        XCTAssertNil(laterTrip(pushedBy: edited, trips: trips))
    }

    func testTripAlreadyOverLimitIsReportedOnlyIfItGetsWorse() {
        let tooLong = trip("2027-04-01", "2027-07-31") // 122 days
        XCTAssertNil(laterTrip(pushedBy: trip("2026-06-01", "2026-06-10"), trips: [tooLong]))
        XCTAssertEqual(laterTrip(pushedBy: trip("2027-03-01", "2027-03-01"), trips: [tooLong]), tooLong)
    }
}
