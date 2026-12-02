import XCTest

final class TravelStatisticsTests: XCTestCase {
    private let calendar = Calendar.testing()
    private let today = date("2026-10-25")

    // Overlap, repeated country, one-day visit, missing destination, DST,
    // an ongoing trip and a future destination that must not count yet.
    private let trips = [
        trip("2026-10-30", "2026-11-02", .spain, .portugal),
        trip("2026-10-01", "2026-10-03", .austria),
        trip("2026-10-03", "2026-10-05", .italy),
        trip("2026-10-10", "2026-10-10", .austria),
        trip("2026-10-20", "2026-10-20"),
        trip("2026-10-24", "2026-10-29", .romania)
    ]

    private func statistics(_ trips: [Trip], on date: Date? = nil) -> TravelStatistics {
        TravelStatistics(trips: trips, on: date ?? today, calendar: calendar)
    }

    func testNoTrips() {
        let empty = statistics([])
        XCTAssertEqual(empty.tripsTaken, 0)
        XCTAssertEqual(empty.travelDays, 0)
        XCTAssertTrue(empty.visitedCountries.isEmpty)
    }

    func testCountsStartedTripsAndUniqueDaysThroughToday() {
        let stats = statistics(trips)
        XCTAssertEqual(stats.tripsTaken, 5)
        XCTAssertEqual(stats.travelDays, 9)
        XCTAssertEqual(Set(stats.visitedCountries), [.austria, .italy, .romania])
        XCTAssertEqual(stats.tripsWithoutCountry, 1)
    }

    func testTripCountsFromItsEntryDay() {
        let departureDay = statistics([trips[0]], on: date("2026-10-30"))
        XCTAssertEqual(departureDay.tripsTaken, 1)
        XCTAssertEqual(departureDay.travelDays, 1)
        XCTAssertEqual(Set(departureDay.visitedCountries), [.spain, .portugal])
    }

    func testDaylightSavingDoesNotChangeTravelDays() {
        XCTAssertEqual(statistics([trip("2026-03-28", "2026-03-30")]).travelDays, 3)
        XCTAssertEqual(statistics([trip("2026-10-24", "2026-10-26")], on: date("2026-10-26")).travelDays, 3)
    }

    func testNestedTripsCountOnce() {
        XCTAssertEqual(statistics([trip("2026-01-01", "2026-01-10"), trip("2026-01-02", "2026-01-03")]).travelDays, 10)
    }

    func testCountriesNeverChangeTheAllowance() {
        let withCountries = SchengenCalculator(trips: trips, calendar: calendar).summary(on: today)
        let withoutCountries = SchengenCalculator(trips: trips.map {
            Trip(id: $0.id, start: $0.start, end: $0.end)
        }, calendar: calendar).summary(on: today)
        XCTAssertEqual(withCountries, withoutCountries)
    }

    func testCountryListMatchesSchengenMembership() {
        XCTAssertEqual(SchengenCountry.allCases.count, 29)
        XCTAssertNil(SchengenCountry(rawValue: "IE"))
        XCTAssertNil(SchengenCountry(rawValue: "CY"))
    }
}

/// Stored trips from every released version must keep loading.
final class TripStorageFormatTests: XCTestCase {
    private func decode(_ json: String) throws -> [Trip] {
        try JSONDecoder().decode([Trip].self, from: Data(json.utf8))
    }

    private func roundTrip(_ trips: [Trip]) throws -> [Trip] {
        try JSONDecoder().decode([Trip].self, from: JSONEncoder().encode(trips))
    }

    // 805593600 is 2026-07-12 00:00 UTC, i.e. midnight of 12 July in London.
    private let version1_0 = """
    [{"id":"82BCE1A3-F8BA-478F-9325-6C6E0C9E78DF","startDate":805593600,"endDate":805680000}]
    """

    func testVersion1_0PayloadKeepsIDsAndDays() throws {
        let decoded = try decode(version1_0)
        XCTAssertEqual(decoded.count, 1)
        XCTAssertTrue(decoded[0].countries.isEmpty)
        XCTAssertEqual(decoded[0].id.uuidString, "82BCE1A3-F8BA-478F-9325-6C6E0C9E78DF")
        XCTAssertEqual(decoded[0].start, Trip.legacyDay(Date(timeIntervalSinceReferenceDate: 805593600)))
        XCTAssertEqual(decoded[0].end, decoded[0].start.adding(days: 1))
    }

    func testVersion1_2PayloadKeepsItsSingleCountry() throws {
        let decoded = try decode("""
        [{"id":"82BCE1A3-F8BA-478F-9325-6C6E0C9E78DF","startDate":805593600,"endDate":805680000,"country":"IT"}]
        """)
        XCTAssertEqual(decoded[0].countries, [.italy])
    }

    // Midnight in any zone less than twelve hours from Vienna maps back to the same day.
    func testLegacyMidnightKeepsItsDayInEveryZone() {
        for zone in ["America/Los_Angeles", "America/New_York", "Europe/Vienna", "Asia/Tokyo", "Pacific/Auckland"] {
            let midnight = date("2026-03-29", in: .testing(zone))
            XCTAssertEqual(Trip.legacyDay(midnight, calendar: .testing()), CalendarDay("2026-03-29"), zone)
        }
    }

    func testCountriesRoundTrip() throws {
        let mixed = try decode(version1_0) + [trip("2026-10-01", "2026-10-03", .austria, .italy)]
        XCTAssertEqual(try roundTrip(mixed), mixed)
        var edited = mixed[0]
        edited.countries = [.romania, .bulgaria]
        XCTAssertEqual(try roundTrip([edited])[0].countries, [.romania, .bulgaria])
        edited.countries = []
        XCTAssertTrue(try roundTrip([edited])[0].countries.isEmpty)
    }

    func testTripsAreStoredAsPlainCalendarDays() throws {
        let stored = String(decoding: try JSONEncoder().encode([trip("2026-10-01", "2026-10-03")]), as: UTF8.self)
        XCTAssertTrue(stored.contains("\"start\":\"2026-10-01\""), stored)
        XCTAssertTrue(stored.contains("\"end\":\"2026-10-03\""), stored)
    }

    func testStoredTripKeepsItsDaysInEveryTimeZone() {
        let stored = trip("2026-10-05", "2026-10-07")
        for zone in ["America/Los_Angeles", "Asia/Tokyo", "Pacific/Kiritimati"] {
            let abroad = Calendar.testing(zone)
            XCTAssertEqual(abroad.component(.day, from: stored.start.date(in: abroad)), 5, zone)
            let lateOnLastDay = abroad.date(from: DateComponents(year: 2026, month: 10, day: 7, hour: 23))!
            XCTAssertEqual(SchengenCalculator(trips: [stored], calendar: abroad).summary(on: lateOnLastDay).usedToday, 3, zone)
        }
    }

    func testCalendarDayOrdinals() {
        for ordinal in stride(from: -800_000, through: 800_000, by: 997) {
            XCTAssertEqual(CalendarDay(ordinal: ordinal).ordinal, ordinal)
        }
        XCTAssertEqual(CalendarDay(year: 1970, month: 1, day: 1).ordinal, 0)
        XCTAssertEqual(CalendarDay("2024-02-29").adding(days: 1), CalendarDay("2024-03-01"))
    }
}
