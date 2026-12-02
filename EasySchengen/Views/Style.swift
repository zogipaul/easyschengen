import SwiftUI

#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String {
        rawValue
    }

    var title: LocalizedStringKey {
        switch self {
        case .system:
            return "System"
        case .light:
            return "Light"
        case .dark:
            return "Dark"
        }
    }

    var symbol: String {
        switch self {
        case .system:
            return "circle.lefthalf.filled"
        case .light:
            return "sun.max.fill"
        case .dark:
            return "moon.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }
}

extension Color {
    static let appBackground = adaptive(
        light: RGB(0.96, 0.97, 0.99),
        dark: RGB(0.035, 0.055, 0.09)
    )
    static let appSurface = adaptive(
        light: RGB(1.00, 1.00, 1.00, 0.92),
        dark: RGB(0.075, 0.105, 0.16, 0.94)
    )
    static let appElevatedSurface = adaptive(
        light: RGB(0.965, 0.975, 0.995),
        dark: RGB(0.105, 0.14, 0.21)
    )
    static let appBorder = adaptive(
        light: RGB(0.12, 0.22, 0.38, 0.09),
        dark: RGB(0.70, 0.82, 1.00, 0.12)
    )
    static let ink = adaptive(
        light: RGB(0.07, 0.12, 0.22),
        dark: RGB(0.93, 0.96, 1.00)
    )
    static let trip = adaptive(
        light: RGB(0.14, 0.34, 0.92),
        dark: RGB(0.35, 0.58, 1.00)
    )
    static let available = adaptive(
        light: RGB(0.04, 0.58, 0.47),
        dark: RGB(0.24, 0.82, 0.66)
    )
    static let unavailable = adaptive(
        light: RGB(0.68, 0.16, 0.14),
        dark: RGB(0.95, 0.42, 0.38)
    )
    static let lastDay = adaptive(
        light: RGB(0.96, 0.45, 0.12),
        dark: RGB(1.00, 0.65, 0.28)
    )

    /// Primary accent. Turns festive red while the holiday theme is active.
    static var brandIndigo: Color {
        HolidaySeason.isActive ? festiveRed : classicIndigo
    }
    static var brandCyan: Color {
        HolidaySeason.isActive ? festiveGreen : classicCyan
    }

    static let classicIndigo = Color(red: 0.20, green: 0.29, blue: 0.88)
    static let classicCyan = Color(red: 0.05, green: 0.68, blue: 0.72)
    static let festiveRed = Color(red: 0.78, green: 0.11, blue: 0.19)
    static let festiveGreen = Color(red: 0.06, green: 0.50, blue: 0.32)
    static let festiveGold = Color(red: 1.00, green: 0.80, blue: 0.30)
    static let snow = adaptive(
        light: RGB(0.60, 0.70, 0.86, 0.75),
        dark: RGB(1.00, 1.00, 1.00, 0.85)
    )

    private struct RGB {
        var red: Double
        var green: Double
        var blue: Double
        var alpha: Double

        init(_ red: Double, _ green: Double, _ blue: Double, _ alpha: Double = 1) {
            self.red = red
            self.green = green
            self.blue = blue
            self.alpha = alpha
        }
    }

    private static func adaptive(light: RGB, dark: RGB) -> Color {
        #if os(iOS)
        return Color(uiColor: UIColor { traits in
            let color = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: color.red,
                green: color.green,
                blue: color.blue,
                alpha: color.alpha
            )
        })
        #elseif os(macOS)
        return Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let color = isDark ? dark : light
            return NSColor(
                red: color.red,
                green: color.green,
                blue: color.blue,
                alpha: color.alpha
            )
        })
        #else
        return Color(
            red: light.red,
            green: light.green,
            blue: light.blue,
            opacity: light.alpha
        )
        #endif
    }
}

extension LinearGradient {
    /// Background of the allowance hero and the trip editor summary.
    static var hero: LinearGradient {
        HolidaySeason.isActive ? festiveHero : classicHero
    }

    private static let classicHero = LinearGradient(
        colors: [Color(red: 0.10, green: 0.16, blue: 0.46), Color(red: 0.08, green: 0.43, blue: 0.48)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    private static let festiveHero = LinearGradient(
        colors: [Color(red: 0.74, green: 0.09, blue: 0.17), Color(red: 0.36, green: 0.03, blue: 0.10)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

/// Seasonal theming: a Christmas look from 30 November to 6 January that
/// switches itself off afterwards. Users can turn it off from the
/// appearance menu.
enum HolidaySeason {
    static let preferenceKey = "holidayThemeEnabled"

    static func isInSeason(_ date: Date = AppClock.now, calendar: Calendar = .current) -> Bool {
        let components = calendar.dateComponents([.month, .day], from: date)
        switch components.month {
        case 11: return (components.day ?? 0) >= 30
        case 12: return true
        case 1: return (components.day ?? .max) <= 6
        default: return false
        }
    }

    static var isActive: Bool {
        guard isInSeason() else { return false }
        return UserDefaults.standard.object(forKey: preferenceKey) as? Bool ?? true
    }
}

/// Lightweight falling snow drawn with Canvas. Purely decorative: it ignores
/// touches, is hidden from VoiceOver and stands still with Reduce Motion.
struct SnowfallView: View {
    var flakeCount = 46
    var color: Color = .snow

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Flake {
        var x: Double
        var phase: Double
        var size: Double
        var speed: Double
        var sway: Double
        var opacity: Double
    }

    private var flakes: [Flake] {
        var seed: UInt64 = 0x5EED_C0DE
        func next() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed >> 11) / Double(1 << 53)
        }
        return (0..<flakeCount).map { _ in
            Flake(
                x: next(),
                phase: next(),
                size: 2 + next() * 4,
                speed: 14 + next() * 26,
                sway: 0.4 + next() * 0.8,
                opacity: 0.35 + next() * 0.65
            )
        }
    }

    var body: some View {
        let flakes = flakes
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                let travel = size.height + 20
                for flake in flakes {
                    let y = (flake.phase * travel + time * flake.speed)
                        .truncatingRemainder(dividingBy: travel) - 10
                    let x = flake.x * size.width + sin(time * flake.sway + flake.phase * 6.28) * 14
                    let rect = CGRect(x: x - flake.size / 2, y: y - flake.size / 2, width: flake.size, height: flake.size)
                    context.fill(Path(ellipseIn: rect), with: .color(color.opacity(flake.opacity)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    func sectionSurface() -> some View {
        self
            .padding(18)
            .background(Color.appSurface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.appBorder)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 18, y: 8)
    }

    func appBackground() -> some View {
        self.background {
            ZStack {
                Color.appBackground
                RadialGradient(
                    colors: [Color.brandIndigo.opacity(0.13), .clear],
                    center: .topTrailing,
                    startRadius: 0,
                    endRadius: 420
                )
                RadialGradient(
                    colors: [Color.brandCyan.opacity(HolidaySeason.isActive ? 0.12 : 0.08), .clear],
                    center: .bottomLeading,
                    startRadius: 0,
                    endRadius: 360
                )
                if HolidaySeason.isActive {
                    SnowfallView()
                }
            }
            .ignoresSafeArea()
        }
    }

    @ViewBuilder
    func inlineNavigationTitleWhenAvailable() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}
