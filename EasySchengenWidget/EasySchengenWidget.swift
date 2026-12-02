import SwiftUI
import WidgetKit

struct TripCountdownEntry: TimelineEntry {
    let date: Date
    let countdown: TripCountdown?
}

struct TripCountdownProvider: TimelineProvider {
    private let calendar = Calendar.schengen

    func placeholder(in context: Context) -> TripCountdownEntry {
        let today = CalendarDay(.now, calendar: calendar)
        let trip = Trip(start: today.adding(days: 12), end: today.adding(days: 18))
        return TripCountdownEntry(date: .now, countdown: TripCountdown(trips: [trip], on: today))
    }

    func getSnapshot(in context: Context, completion: @escaping (TripCountdownEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TripCountdownEntry>) -> Void) {
        let now = Date.now
        let nextUpdate = TripCountdown.nextRefresh(after: now, calendar: calendar)
        completion(Timeline(entries: [entry(at: now)], policy: .after(nextUpdate)))
    }

    private func entry(at date: Date) -> TripCountdownEntry {
        let today = CalendarDay(date, calendar: calendar)
        return TripCountdownEntry(date: date, countdown: TripCountdown(trips: TripStore.load(), on: today))
    }
}

struct TripCountdownWidgetView: View {
    var entry: TripCountdownProvider.Entry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let countdown = entry.countdown {
                countdownContent(countdown)
            } else {
                emptyContent
            }
        }
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: [Color(red: 0.04, green: 0.19, blue: 0.48), Color(red: 0.08, green: 0.45, blue: 0.35)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        .foregroundStyle(.white)
    }

    private func countdownContent(_ countdown: TripCountdown) -> some View {
        let trip = countdown.trip
        let current = countdown.isCurrent

        return VStack(alignment: .leading, spacing: family == .systemSmall ? 4 : 8) {
            HStack {
                Text(current ? "TRIP IN PROGRESS" : "NEXT SCHENGEN TRIP")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                Image(systemName: "airplane.departure")
                    .foregroundStyle(.white.opacity(0.9))
            }

            Spacer(minLength: 0)

            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text("\(countdown.days)")
                    .font(.system(size: family == .systemSmall ? 46 : 52, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.7)
                Text(countdown.days == 1 ? "DAY" : "DAYS")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.75))
            }

            Text(current ? "remaining, including today" : "until your next trip")
                .font(.caption.weight(.semibold))

            Group {
                if current {
                    Text("Ends \(trip.endDate.formatted(.dateTime.day().month(.abbreviated).year()))")
                } else {
                    Text(trip.startDate.formatted(.dateTime.day().month(.abbreviated).year()))
                }
            }
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.75))

            if family != .systemSmall, let countries = trip.countries.title {
                Text(countries)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
            }
        }
    }

    private var emptyContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "calendar.badge.plus")
                .font(.title2)
            Spacer()
            Text("Your next EU trip")
                .font(.headline)
            Text("Plan a trip in Easy Schengen to start the countdown.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.75))
        }
    }
}

struct EasySchengenCountdownWidget: Widget {
    let kind = "EasySchengenCountdownWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TripCountdownProvider()) { entry in
            TripCountdownWidgetView(entry: entry)
        }
        .configurationDisplayName("Next EU Trip")
        .description("Count down the days until your next Schengen trip.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct EasySchengenWidgetBundle: WidgetBundle {
    var body: some Widget {
        EasySchengenCountdownWidget()
    }
}
