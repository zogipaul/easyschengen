import XCTest

/// Drives the main flows in a debug build with fixed trips and a fixed day
/// (Sunday, 25 October 2026). Scenarios are defined in `SeedMode.swift`.
final class EasySchengenUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(_ scenario: String, german: Bool = false, keepingData: Bool = false) {
        app.launchArguments = [
            "-seedScenario", scenario,
            "-seedDate", "2026-10-25",
            "-seedKeepsData", keepingData ? "YES" : "NO",
            "-AppleLanguages", german ? "(de)" : "(en)",
            "-AppleLocale", german ? "de_DE" : "en_US"
        ]
        app.launch()
    }

    private func element(_ label: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    private func element(containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func tripRow(_ text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'trip, ' AND label CONTAINS %@", text)).firstMatch
    }

    private func assertExists(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "Missing \(element)", file: file, line: line)
    }

    private func assertDisappears(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForNonExistence(timeout: 10), "Still there: \(element)", file: file, line: line)
    }

    /// The trip list sits below the calendar and loads lazily.
    private func scrollTo(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        for _ in 0..<8 {
            if element.exists && element.isHittable { return }
            app.swipeUp(velocity: .slow)
        }
        XCTFail("Cannot scroll to \(element)", file: file, line: line)
    }

    private func openNewTrip() {
        app.navigationBars.buttons["Add trip"].tap()
        assertExists(app.navigationBars["Plan a trip"])
    }

    private func leaveCountryPicker() {
        let bar = app.navigationBars["Schengen countries"]
        assertExists(bar)
        bar.buttons.firstMatch.tap()
        assertDisappears(bar)
    }

    func testAddedTripReducesAllowanceAndSurvivesRelaunch() {
        launch("empty")
        assertExists(element("90 days available"))
        openNewTrip()

        app.buttons["Schengen countries"].tap()
        let search = app.searchFields.firstMatch
        assertExists(search)
        search.tap()
        search.typeText("Ital")
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Italy'")).firstMatch.tap()
        app.buttons["close"].tap() // The active search hides the back button.
        leaveCountryPicker()

        assertExists(app.navigationBars["Plan a trip"])
        app.buttons["Save"].tap()
        assertDisappears(app.navigationBars["Plan a trip"])
        assertExists(element("89 days available"))

        app.terminate()
        launch("empty", keepingData: true)
        assertExists(element("89 days available"))
        scrollTo(tripRow("Italy"))
    }

    func testCancelDiscardsTheTrip() {
        launch("empty")
        openNewTrip()
        app.buttons["Cancel"].tap()
        assertDisappears(app.navigationBars["Plan a trip"])
        assertExists(element("90 days available"))
    }

    func testEditingChangesTheDestination() {
        launch("currentTrip")
        assertExists(element("86 days available"))
        let row = tripRow("Italy")
        scrollTo(row)
        row.tap()
        assertExists(app.navigationBars["Edit trip"])
        app.buttons["Schengen countries"].tap()
        app.buttons["Clear selection"].tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Austria'")).firstMatch.tap()
        leaveCountryPicker()
        app.buttons["Save"].tap()

        assertDisappears(app.navigationBars["Edit trip"])
        assertExists(tripRow("Austria"))
        XCTAssertFalse(tripRow("Italy").exists)
    }

    func testDeletingAsksFirstAndRestoresAllowance() {
        launch("currentTrip")
        let row = tripRow("Italy")
        scrollTo(row)
        row.tap()
        assertExists(app.navigationBars["Edit trip"])
        let delete = app.buttons.matching(NSPredicate(format: "label == 'Delete trip'"))
        scrollTo(delete.firstMatch)
        delete.firstMatch.tap()

        assertExists(element("This removes the trip and recalculates your allowance."))
        delete.element(boundBy: delete.count - 1).tap()
        assertExists(element("Start with your first trip"))
        for _ in 0..<8 {
            if element("90 days available").exists { return }
            app.swipeDown()
        }
        XCTFail("Allowance was not restored to 90 days")
    }

    func testSavingIsBlockedWhenTheLimitIsReached() {
        launch("limitReached")
        assertExists(element("0 days available"))
        assertExists(element("No stay available from today"))
        openNewTrip()
        assertExists(element("No entry available"))
        XCTAssertFalse(app.buttons["Save"].isEnabled)
    }

    // Regression: the editor said the trip fits although a later trip went over the limit.
    func testWarnsWhenALaterTripWouldExceedTheLimit() {
        launch("fullTripPlanned")
        openNewTrip()
        assertExists(element(containing: "your trip starting Nov 24, 2026 would exceed the 90/180-day limit"))
        XCTAssertFalse(element(containing: "This trip fits").exists)
        XCTAssertTrue(app.buttons["Save"].isEnabled)
    }

    func testUnreadableDataShowsAWarningAndKeepsReadableTrips() {
        launch("unreadableData")
        assertExists(app.alerts["Some saved data could not be read"])
        app.alerts.buttons["OK"].tap()
        scrollTo(tripRow("Spain"))
    }

    func testGermanInterface() {
        launch("typical", german: true)
        assertExists(element("80 Tage verfügbar"))
        app.navigationBars.buttons["Reise hinzufügen"].tap()
        assertExists(app.buttons["Sichern"])
        assertExists(app.buttons["Abbrechen"])
    }
}
