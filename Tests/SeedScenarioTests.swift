import XCTest

/// UI tests rely on these scenarios being what their names say.
final class SeedScenarioTests: XCTestCase {
    private let today = CalendarDay("2026-10-25")

    private func summary(_ scenario: SeedScenario) -> SchengenSummary {
        SchengenCalculator(trips: scenario.trips(today: today), calendar: .testing()).summary(on: date("2026-10-25"))
    }

    func testAllowances() {
        XCTAssertEqual(summary(.empty).availableToday, 90)
        XCTAssertEqual(summary(.typical).availableToday, 80)
        XCTAssertEqual(summary(.currentTrip).availableToday, 86)
        XCTAssertEqual(summary(.limitReached).availableToday, 0)
        XCTAssertNil(summary(.limitReached).lastContinuousDay)
    }

    func testFullTripPlannedLeavesNoRoomBeforeIt() {
        let trips = SeedScenario.fullTripPlanned.trips(today: today)
        let calculator = SchengenCalculator(trips: trips, calendar: .testing())
        XCTAssertNil(trips.first.flatMap { calculator.laterTripPushedOverLimit(by: $0) })
        XCTAssertEqual(calculator.laterTripPushedOverLimit(by: Trip(start: today, end: today)), trips[0])
    }

    func testPayloadsLoadFromStorage() {
        let suite = "easy-schengen.seed-tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        for scenario in SeedScenario.allCases {
            defaults.set(scenario.payload(today: today), forKey: TripStore.storageKey)
            let result = TripStore.loadResult(from: defaults)
            XCTAssertEqual(result.trips.count, scenario.trips(today: today).count, scenario.rawValue)
            XCTAssertEqual(result.unreadableTrips, scenario == .unreadableData ? 1 : 0, scenario.rawValue)
        }
    }
}
