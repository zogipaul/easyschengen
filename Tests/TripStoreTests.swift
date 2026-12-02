import XCTest

final class TripStoreTests: XCTestCase {
    private let suite = "easy-schengen.store-tests.\(UUID().uuidString)"
    private lazy var defaults = UserDefaults(suiteName: suite)!
    private let key = TripStore.storageKey

    private let partlyBroken = Data("""
    [{"id":"82BCE1A3-F8BA-478F-9325-6C6E0C9E78DF","start":"2026-10-01","end":"2026-10-03"},
     {"id":"not-a-uuid","start":"2026-11-01","end":"2026-11-02"}]
    """.utf8)
    private let garbage = Data("{\"unexpected\":true}".utf8)

    private var backups: [Data]? { defaults.array(forKey: TripStore.backupKey) as? [Data] }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
    }

    // Renaming either would make every user's trips disappear after an update.
    func testStorageLocationNeverChanges() {
        XCTAssertEqual(TripStore.storageKey, "easy-schengen.trips")
        XCTAssertEqual(TripStore.appGroupIdentifier, "group.com.easyschengen.app")
    }

    func testEmptyStorageIsNotAnError() {
        let result = TripStore.loadResult(from: defaults)
        XCTAssertTrue(result.trips.isEmpty)
        XCTAssertFalse(result.hasIssue)
    }

    func testSavedTripsLoadSorted() {
        let later = trip("2026-11-01", "2026-11-02", .spain)
        let earlier = trip("2026-10-01", "2026-10-03")
        TripStore.save([later, earlier], to: defaults)
        XCTAssertEqual(TripStore.loadResult(from: defaults).trips, [earlier, later])
    }

    func testLegacyInstantsAreRewrittenOnceAsCalendarDays() {
        defaults.set(Data("""
        [{"id":"82BCE1A3-F8BA-478F-9325-6C6E0C9E78DF","startDate":805593600,"endDate":805680000}]
        """.utf8), forKey: key)
        let migrated = TripStore.loadResult(from: defaults)
        XCTAssertEqual(migrated.trips.count, 1)
        XCTAssertFalse(migrated.hasIssue)
        let rewritten = String(decoding: defaults.data(forKey: key)!, as: UTF8.self)
        XCTAssertTrue(rewritten.contains("\"start\""), rewritten)
        XCTAssertFalse(rewritten.contains("startDate"), rewritten)
        XCTAssertEqual(TripStore.loadResult(from: defaults).trips, migrated.trips)
    }

    // One broken trip must not take the others down, and the original
    // bytes stay untouched until the user saves.
    func testReadableTripsAreSalvagedAndOriginalIsBackedUp() {
        defaults.set(partlyBroken, forKey: key)
        let salvaged = TripStore.loadResult(from: defaults)
        XCTAssertEqual(salvaged.trips.count, 1)
        XCTAssertEqual(salvaged.unreadableTrips, 1)
        XCTAssertTrue(salvaged.hasIssue)
        XCTAssertEqual(defaults.data(forKey: key), partlyBroken)
        XCTAssertEqual(backups, [partlyBroken])
    }

    func testBackupIsNotDuplicatedAndSurvivesSaving() {
        defaults.set(partlyBroken, forKey: key)
        let salvaged = TripStore.loadResult(from: defaults)
        _ = TripStore.loadResult(from: defaults)
        TripStore.save(salvaged.trips, to: defaults)
        XCTAssertEqual(backups, [partlyBroken])
        XCTAssertEqual(TripStore.loadResult(from: defaults).trips, salvaged.trips)
    }

    func testUnreadablePayloadIsReportedAndAddedToBackups() {
        defaults.set(partlyBroken, forKey: key)
        _ = TripStore.loadResult(from: defaults)
        defaults.set(garbage, forKey: key)
        let unreadable = TripStore.loadResult(from: defaults)
        XCTAssertTrue(unreadable.trips.isEmpty)
        XCTAssertNil(unreadable.unreadableTrips)
        XCTAssertTrue(unreadable.hasIssue)
        XCTAssertEqual(backups, [partlyBroken, garbage])
    }
}
