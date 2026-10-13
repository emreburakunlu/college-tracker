//
//  Theme.swift
//  CollegeTracker
//
//  Design system — warm, welcoming, study-app inspired (Forest / Flora /
//  Bear-style earthy palettes) rather than the cold indigo-on-grey it started
//  with. Light card-on-background layout, circular progress rings, capsule pills.
//
//  ─────────────────────────────────────────────────────────────────────────
//  SWAPPING THE PALETTE
//
//  Every colour in the app resolves through `Theme`, and `Theme` reads from a
//  single `Palette` value. To try a different look, change ONE line:
//
//      static let palette: Palette = .terracotta      // ← change this
//
//  Available: .terracotta (default), .sunset, .matcha
//  Adding another is just another `static let` in the Palette extension below.
//  ─────────────────────────────────────────────────────────────────────────
//

import SwiftUI

// MARK: - Palette

/// A complete colour scheme. Every value has a light and a dark variant so the
/// app stays legible in both appearances.
struct Palette {
    let name: String

    /// Primary brand colour — rings, icons, links, selected states.
    let accent: Color
    /// Secondary brand colour — the far end of the brand gradient.
    let accent2: Color

    /// App background behind the cards.
    let background: Color
    /// A slightly deeper background tone, used for the soft top-down wash.
    let backgroundDeep: Color
    /// Card surface.
    let card: Color

    /// Good / on-track.
    let success: Color
    /// Needs attention.
    let warning: Color
    /// At risk.
    let danger: Color
    /// Informational third accent — the credits ring, quiet highlights.
    let info: Color
    /// Warm muted grey for "nothing here yet" states.
    let neutral: Color

    /// Card shadow — warm rather than pure black, which reads much softer.
    let shadow: Color
}

extension Palette {

    /// Fired clay + amber on warm cream. Grounded and calm — the default.
    static let terracotta = Palette(
        name: "Terracotta",
        accent:         .dyn(light: 0xC2603F, dark: 0xE08A62),
        accent2:        .dyn(light: 0xE8A552, dark: 0xF0BC77),
        background:     .dyn(light: 0xFBF4EB, dark: 0x17120E),
        backgroundDeep: .dyn(light: 0xF4E7D8, dark: 0x1F1813),
        card:           .dyn(light: 0xFFFDFA, dark: 0x241C17),
        success:        .dyn(light: 0x6E9B5F, dark: 0x92BC82),
        warning:        .dyn(light: 0xD98324, dark: 0xEDA653),
        danger:         .dyn(light: 0xC1483A, dark: 0xE0705F),
        info:           .dyn(light: 0x4E8D8B, dark: 0x74B5B2),
        neutral:        .dyn(light: 0x9A8C7E, dark: 0xA8988A),
        shadow:         .dyn(light: 0x5C4433, dark: 0x000000)
    )

    /// Coral + apricot on blush. Brighter and friendlier.
    static let sunset = Palette(
        name: "Sunset",
        accent:         .dyn(light: 0xE0654F, dark: 0xF08A73),
        accent2:        .dyn(light: 0xF2A65A, dark: 0xF7BE83),
        background:     .dyn(light: 0xFFF5EF, dark: 0x1A1211),
        backgroundDeep: .dyn(light: 0xFBE6DC, dark: 0x231816),
        card:           .dyn(light: 0xFFFCFA, dark: 0x2B1F1C),
        success:        .dyn(light: 0x5FA88C, dark: 0x84C7AC),
        warning:        .dyn(light: 0xEFA23C, dark: 0xF5BC6C),
        danger:         .dyn(light: 0xD14A4A, dark: 0xEE7B7B),
        info:           .dyn(light: 0x7C6BB0, dark: 0xA294D4),
        neutral:        .dyn(light: 0xA3928C, dark: 0xB0A099),
        shadow:         .dyn(light: 0x6B3B2E, dark: 0x000000)
    )

    /// Matcha green + oat. The closest to Forest's own look.
    static let matcha = Palette(
        name: "Matcha",
        accent:         .dyn(light: 0x6B8E4E, dark: 0x9CBE7C),
        accent2:        .dyn(light: 0xAEC98A, dark: 0xC6DCA6),
        background:     .dyn(light: 0xF7F5EB, dark: 0x131610),
        backgroundDeep: .dyn(light: 0xEBEBD8, dark: 0x1B1F17),
        card:           .dyn(light: 0xFEFEF9, dark: 0x1F241B),
        success:        .dyn(light: 0x4F8A57, dark: 0x7FBA87),
        warning:        .dyn(light: 0xDDA13B, dark: 0xEFBC6B),
        danger:         .dyn(light: 0xC4604A, dark: 0xE08872),
        info:           .dyn(light: 0x5D8FA8, dark: 0x87B6CD),
        neutral:        .dyn(light: 0x99987F, dark: 0xA9A891),
        shadow:         .dyn(light: 0x38401F, dark: 0x000000)
    )
}

// MARK: - Hex + dynamic colour helpers

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red:   Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >>  8) & 0xFF) / 255,
            blue:  Double( hex        & 0xFF) / 255,
            opacity: 1
        )
    }

    /// A colour that resolves differently in light and dark appearance.
    static func dyn(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(Color(hex: dark))
                : UIColor(Color(hex: light))
        })
    }
}

// MARK: - Design tokens

enum Theme {

    /// ← The one line to change when trying a different look.
    static let palette: Palette = .terracotta

    // Brand
    static var accent:  Color { palette.accent }
    static var accent2: Color { palette.accent2 }

    // Surfaces
    static var background:     Color { palette.background }
    static var backgroundDeep: Color { palette.backgroundDeep }
    static var card:           Color { palette.card }
    static var shadow:         Color { palette.shadow }

    // Semantic
    static var success: Color { palette.success }
    static var warning: Color { palette.warning }
    static var danger:  Color { palette.danger }
    static var info:    Color { palette.info }
    static var neutral: Color { palette.neutral }

    // Metric ring colours
    static var ringCumulative: Color { palette.accent }
    static var ringTerm:       Color { palette.success }
    static var ringCredits:    Color { palette.info }

    static var brandGradient: LinearGradient {
        LinearGradient(colors: [accent, accent2],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// Soft top-down wash used behind every screen instead of a flat fill.
    static var backgroundGradient: LinearGradient {
        LinearGradient(colors: [backgroundDeep, background],
                       startPoint: .top, endPoint: .bottom)
    }

    // MARK: Semantic colour helpers

    static func gpaColor(_ gpa: Double) -> Color {
        switch gpa {
        case 3.5...:    return success   // excellent
        case 3.0..<3.5: return accent    // good
        case 2.0..<3.0: return warning   // average
        default:        return danger    // at risk
        }
    }

    static func letterColor(_ grade: LetterGrade) -> Color {
        // Pass/fail grades carry no GPA points, so scoring them on the GPA
        // colour ramp would wrongly paint them red.
        grade.isPassFail ? info : gpaColor(grade.points)
    }

    static func statusColor(_ status: StudyStatus) -> Color {
        switch status {
        case .notStarted: return neutral
        case .studying:   return warning
        case .done:       return success
        }
    }

    static func scoreColor(_ score: Double) -> Color {
        switch score {
        case 85...:   return success
        case 70..<85: return accent
        case 55..<70: return warning
        default:      return danger
        }
    }

    // MARK: Coaching insight

    static func coachingMessage(gpa: Double?, upcomingCount: Int) -> String {
        guard let gpa else {
            return "Add your courses and grades to start tracking your academic progress."
        }
        switch gpa {
        case 3.5...:
            return upcomingCount > 0
                ? "Excellent performance! \(upcomingCount) upcoming assessment\(upcomingCount == 1 ? "" : "s") ahead — stay sharp to hold your lead."
                : "Outstanding! Your GPA puts you on Dean's List territory. Keep the momentum."
        case 3.0..<3.5:
            return "Good standing. A strong push on your next exams could push you past 3.5."
        case 2.5..<3.0:
            return "You're passing, but there's room to improve. Prioritise your weaker subjects."
        case 2.0..<2.5:
            return "Some courses need attention. Prepare well for your remaining assessments."
        default:
            return "Critical: some courses are at risk. Consider visiting your academic advisor soon."
        }
    }
}

// MARK: - MetricRing  (large health-app style circular indicator)

struct MetricRing: View {
    let fraction:  Double
    let label:     String
    let valueText: String
    let color:     Color
    var size:      CGFloat = 88
    var lineWidth: CGFloat = 10

    @State private var animatedFraction: Double = 0
    private var clipped: Double { min(max(fraction, 0), 1) }

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .stroke(color.opacity(0.15), lineWidth: lineWidth)
                Circle()
                    .trim(from: 0, to: animatedFraction)
                    .stroke(
                        AngularGradient(
                            colors: [color.opacity(0.15), color],
                            center: .center,
                            startAngle: .degrees(0),
                            endAngle: .degrees(360 * animatedFraction)
                        ),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                Text(valueText)
                    .font(.system(size: size * 0.23, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
            }
            .frame(width: size, height: size)

            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .onAppear {
            animatedFraction = 0
            withAnimation(.easeOut(duration: 1.1)) {
                animatedFraction = clipped
            }
        }
        .onChange(of: fraction) { _, newVal in
            withAnimation(.easeOut(duration: 0.6)) {
                animatedFraction = min(max(newVal, 0), 1)
            }
        }
    }
}

// MARK: - GPARing  (compact ring used inside semester cards)

struct GPARing: View {
    let gpa: Double?
    var size: CGFloat = 72
    var lineWidth: CGFloat = 8

    @State private var animatedFraction: Double = 0
    private var targetFraction: Double { min(max((gpa ?? 0) / 4.0, 0), 1) }
    private var color: Color { gpa.map(Theme.gpaColor) ?? Theme.neutral }

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.15), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: animatedFraction)
                .stroke(
                    AngularGradient(
                        colors: [color.opacity(0.15), color],
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360 * animatedFraction)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(gpa?.gpaString ?? "—")
                    .font(.system(size: size * 0.26, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
                Text("GPA")
                    .font(.system(size: size * 0.13, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .onAppear {
            animatedFraction = 0
            withAnimation(.easeOut(duration: 1.1)) {
                animatedFraction = targetFraction
            }
        }
        .onChange(of: gpa) { _, _ in
            withAnimation(.easeOut(duration: 0.6)) {
                animatedFraction = targetFraction
            }
        }
    }
}

// MARK: - AppBackground  (soft warm wash behind every screen)

struct AppBackground: View {
    var body: some View {
        Theme.backgroundGradient.ignoresSafeArea()
    }
}

// MARK: - AppCard  (rounded surface with a soft warm shadow + hairline)

struct AppCard<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        content()
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            // A warm-tinted shadow plus a barely-there border reads much softer
            // than a hard black drop shadow on a cream background.
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(Theme.accent.opacity(0.07), lineWidth: 1)
            )
            .shadow(color: Theme.shadow.opacity(0.10), radius: 10, x: 0, y: 4)
    }
}

// MARK: - IconTile  (the rounded square icon used on course / element headers)

struct IconTile: View {
    let systemImage: String
    var size: CGFloat = 44
    var tint: Color = Theme.accent

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                .fill(
                    LinearGradient(colors: [tint.opacity(0.22), tint.opacity(0.10)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                )
            Image(systemName: systemImage)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(tint)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - LetterBadge

struct LetterBadge: View {
    let grade: LetterGrade?

    private var tint: Color { grade.map(Theme.letterColor) ?? Theme.neutral }

    var body: some View {
        Text(grade?.rawValue ?? "—")
            .font(.subheadline.weight(.bold))
            .monospaced()
            .foregroundStyle(.white)
            .frame(minWidth: 38)
            .padding(.vertical, 5)
            .padding(.horizontal, 9)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        LinearGradient(colors: [tint, tint.opacity(0.78)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
            )
            .shadow(color: tint.opacity(0.28), radius: 4, x: 0, y: 2)
    }
}

// MARK: - StatusChip

struct StatusChip: View {
    let status: StudyStatus
    var body: some View {
        Label(status.rawValue, systemImage: status.systemImage)
            .font(.caption.weight(.medium))
            .foregroundStyle(Theme.statusColor(status))
            .padding(.vertical, 3)
            .padding(.horizontal, 8)
            .background(Capsule().fill(Theme.statusColor(status).opacity(0.14)))
    }
}

// MARK: - InfoPill  (stat shown in card footers)

struct InfoPill: View {
    let title: String
    let value: String
    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(.headline.weight(.semibold))
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - EmptyHint

struct EmptyHint: View {
    let icon: String
    let title: String
    let message: String
    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: icon)
        } description: {
            Text(message)
        }
    }
}
