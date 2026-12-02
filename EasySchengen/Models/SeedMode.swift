import Foundation

/// The app's current time. Debug builds can pin it, see `SeedMode`.
enum AppClock {
    static var now: Date {
        #if DEBUG
        if let seed = SeedMode.active { return seed.now }
        #endif
        return .now
    }
}

#if DEBUG
/// Starts the app with known trips on a known day, for UI tests and manual QA:
///
///     -seedScenario limitReached [-seedDate 2026-10-25] [-seedKeepsData YES]
///
/// Seeded launches use their own storage and never touch real trips. Every launch
/// starts fresh unless `seedKeepsData` is set. Release builds contain none of this.
struct SeedMode {
    let defaults: UserDefaults
    let now: Date

    static let active: SeedMode? = {
        let arguments = UserDefaults.standard
        guard let name = arguments.string(forKey: "seedScenario") else { return nil }
        // Fail loudly: a typo must not silently open the real trips.
        guard let scenario = SeedScenario(rawValue: name) else {
            fatalError("Unknown seedScenario \(name). Use one of: \(SeedScenario.allCases.map(\.rawValue).joined(separator: ", "))")
        }
        let dateText = arguments.string(forKey: "seedDate") ?? "2026-10-25"
        guard let today = try? JSONDecoder().decode(CalendarDay.self, from: Data("\"\(dateText)\"".utf8)) else {
            fatalError("seedDate must be yyyy-MM-dd, got \(dateText)")
        }

        let suite = "easy-schengen.seed"
        let defaults = UserDefaults(suiteName: suite)!
        if !arguments.bool(forKey: "seedKeepsData") {
            defaults.removePersistentDomain(forName: suite)
            defaults.set(scenario.payload(today: today), forKey: TripStore.storageKey)
        }
        return SeedMode(defaults: defaults, now: today.date().addingTimeInterval(12 * 60 * 60))
    }()
}

enum SeedScenario: String, CaseIterable {
    /// No trips yet.
    case empty
    /// One past trip and one trip starting in 12 days.
    case typical
    /// On day 4 of a 9-day trip.
    case currentTrip
    /// A 90-day stay ended yesterday, so nothing is available today.
    case limitReached
    /// A 90-day trip starts in 30 days: any day before it pushes it over the limit.
    case fullTripPlanned
    /// One readable trip next to a broken one.
    case unreadableData

    func trips(today: CalendarDay) -> [Trip] {
        func trip(_ start: Int, _ end: Int, _ countries: SchengenCountry...) -> Trip {
            Trip(start: today.adding(days: start), end: today.adding(days: end), countries: countries)
        }
        switch self {
        case .empty: return []
        case .typical: return [trip(-40, -31, .austria, .italy), trip(12, 18, .spain)]
        case .currentTrip: return [trip(-3, 5, .italy)]
        case .limitReached: return [trip(-90, -1, .france)]
        case .fullTripPlanned: return [trip(30, 119, .portugal)]
        case .unreadableData: return [trip(12, 18, .spain)]
        }
    }

    func payload(today: CalendarDay) -> Data {
        let data = try! JSONEncoder().encode(trips(today: today))
        guard self == .unreadableData else { return data }
        return Data(String(decoding: data, as: UTF8.self).dropLast().utf8) + Data(#",{"id":"not-a-uuid"}]"#.utf8)
    }
}
#endif
