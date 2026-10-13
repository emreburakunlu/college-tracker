//
//  Theme.swift
//  CollegeTracker
//
//  "Pop" design system — playful, chunky, colorful. Tokens come from
//  docs/design/DESIGN.md; shared components live in PopComponents.swift.
//
//  Light mode only for now: every token is a fixed hex value and the app
//  forces `.light` at the root (dark mode is not designed yet).
//
//  ─────────────────────────────────────────────────────────────────────────
//  SWAPPING THE FONT
//
//  Every Pop text style resolves through `PopFont.make(size:weight:)`.
//  To switch to Bricolage Grotesque, add the .ttf files to the target, list
//  them under UIAppFonts, and change that one function to return
//  `.custom("BricolageGrotesque-ExtraBold", size: size)` (and the SemiBold
//  face for `.semibold`).
//  ─────────────────────────────────────────────────────────────────────────
//

import SwiftUI

// MARK: - Hex helper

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
}

// MARK: - Font

enum PopFont {
    /// The one place the app's display face is chosen.
    static func make(size: CGFloat, weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

/// The type scale from DESIGN.md. Weight 800 → `.heavy`, 600 → `.semibold`.
enum PopTextStyle {
    case screenTitle   // 34 / 800, -0.02em
    case hero          // 58 / 800, -0.03em
    case sectionTitle  // 20 / 800
    case cardTitle     // 16 / 800
    case body          // 15 / 600
    case meta          // 13 / 600
    case caption       // 12.5 / 600, muted

    var size: CGFloat {
        switch self {
        case .screenTitle:  return 34
        case .hero:         return 58
        case .sectionTitle: return 20
        case .cardTitle:    return 16
        case .body:         return 15
        case .meta:         return 13
        case .caption:      return 12.5
        }
    }

    var weight: Font.Weight {
        switch self {
        case .screenTitle, .hero, .sectionTitle, .cardTitle: return .heavy
        case .body, .meta, .caption:                         return .semibold
        }
    }

    /// Letter spacing as a fraction of the size (CSS `em`).
    var trackingEm: CGFloat {
        switch self {
        case .screenTitle: return -0.02
        case .hero:        return -0.03
        default:           return 0
        }
    }

    var font: Font { PopFont.make(size: size, weight: weight) }
}

extension View {
    /// Applies a Pop text style: font, tracking and color. Captions default to
    /// muted, everything else to ink; pass `color` for text on colored cards.
    func popText(_ style: PopTextStyle, color: Color? = nil) -> some View {
        self
            .font(style.font)
            .tracking(style.size * style.trackingEm)
            .foregroundStyle(color ?? (style == .caption ? Theme.muted : Theme.ink))
    }
}

// MARK: - Design tokens

enum Theme {

    // Colors
    static let ink        = Color(hex: 0x1A1530)
    static let paper      = Color(hex: 0xFAF8F5)
    static let white      = Color(hex: 0xFFFFFF)
    static let muted      = Color(hex: 0x5B5470)
    static let chip       = Color(hex: 0xF0EDF6)
    static let hairline   = Color(hex: 0xD9D4E4)
    static let grape      = Color(hex: 0x7B4DFF)
    static let mint       = Color(hex: 0x27C28A)
    static let tangerine  = Color(hex: 0xFF7A2F)
    static let lemon      = Color(hex: 0xFFD23F)
    static let lilac      = Color(hex: 0xB9A3FF)
    static let lemonTint  = Color(hex: 0xFFF3C2)
    static let danger     = Color(hex: 0xC2281E)

    // Radii
    enum Radius {
        static let hero: CGFloat = 28
        static let card: CGFloat = 22
        static let tile: CGFloat = 15
        static let chip: CGFloat = 15
    }

    // Borders
    enum Border {
        static let card: CGFloat = 2
        static let button: CGFloat = 2.5
    }

    // Hard offset shadow — ink, no blur.
    enum HardShadow {
        static let offset: CGFloat = 4
        static let color = ink
    }

    // Tilts for hero cards (degrees)
    enum Tilt {
        static let cumulative: Double = -1.5
        static let term: Double = 1.2
        static let courseHeader: Double = -1
    }

    // Tab bar
    enum TabBar {
        static let height: CGFloat = 64
        static let sideInset: CGFloat = 20
        static let bottomInset: CGFloat = 26
        /// Room scroll content must leave so its last row clears the bar.
        static let clearance: CGFloat = height + bottomInset
    }

    // MARK: Course accents

    /// Course accents cycle tangerine, mint, lilac, lemon, grape.
    static let courseAccents: [Color] = [tangerine, mint, lilac, lemon, grape]

    static func courseAccent(_ index: Int) -> Color {
        courseAccents[((index % courseAccents.count) + courseAccents.count) % courseAccents.count]
    }

    /// Text color that keeps 4.5:1 contrast on a given accent fill.
    /// Grape is the only accent dark enough to need white.
    static func onAccent(_ index: Int) -> Color {
        textOn(courseAccent(index))
    }

    /// Ink on every Pop fill except the two dark ones (grape, danger).
    static func textOn(_ fill: Color) -> Color {
        fill == grape || fill == danger ? white : ink
    }

    /// A course's place in the accent cycle: its position in its semester,
    /// so it keeps the same color on Home and on its own page.
    static func accentIndex(of course: Course) -> Int {
        guard let semester = course.semester else { return 0 }
        return semester.sortedCourses.firstIndex { $0.persistentModelID == course.persistentModelID } ?? 0
    }

    /// Icon tile color per grade element (DESIGN.md: Midterm grape, Homework lilac).
    static func elementColor(_ category: GradeCategory) -> Color {
        switch category {
        case .final:    return tangerine
        case .midterm:  return grape
        case .quiz:     return mint
        case .homework: return lilac
        case .lab:      return lemon
        }
    }

    // MARK: Semantic color helpers (used by legacy screens too)

    static func gpaColor(_ gpa: Double) -> Color {
        switch gpa {
        case 3.5...:    return mint
        case 3.0..<3.5: return grape
        case 2.0..<3.0: return tangerine
        default:        return danger
        }
    }

    static func letterColor(_ grade: LetterGrade) -> Color {
        // Pass/fail grades carry no GPA points, so scoring them on the GPA
        // colour ramp would wrongly paint them red.
        grade.isPassFail ? lilac : gpaColor(grade.points)
    }

    static func statusColor(_ status: StudyStatus) -> Color {
        switch status {
        case .notStarted: return muted
        case .studying:   return tangerine
        case .done:       return mint
        }
    }

    static func scoreColor(_ score: Double) -> Color {
        switch score {
        case 85...:   return mint
        case 70..<85: return grape
        case 55..<70: return tangerine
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

// MARK: - Legacy names
//
// Screens that have not been redesigned yet still read these. They map the
// old palette roles onto Pop colors so those screens keep compiling and look
// roughly on-brand. Delete each one once nothing references it.

struct Palette {
    let accent: Color
    let accent2: Color
    let background: Color
    let backgroundDeep: Color
    let card: Color
    let success: Color
    let warning: Color
    let danger: Color
    let info: Color
    let neutral: Color
    let shadow: Color

    static let pop = Palette(
        accent:         Theme.grape,
        accent2:        Theme.lilac,
        background:     Theme.paper,
        backgroundDeep: Theme.paper,
        card:           Theme.white,
        success:        Theme.mint,
        warning:        Theme.tangerine,
        danger:         Theme.danger,
        info:           Theme.lilac,
        neutral:        Theme.muted,
        shadow:         Theme.ink
    )
}

extension Theme {
    static var palette: Palette { .pop }

    static var accent:         Color { palette.accent }
    static var accent2:        Color { palette.accent2 }
    static var background:     Color { palette.background }
    static var backgroundDeep: Color { palette.backgroundDeep }
    static var card:           Color { palette.card }
    static var shadow:         Color { palette.shadow }
    static var success:        Color { palette.success }
    static var warning:        Color { palette.warning }
    static var info:           Color { palette.info }
    static var neutral:        Color { palette.neutral }

    static var ringCumulative: Color { grape }
    static var ringTerm:       Color { mint }
    static var ringCredits:    Color { lilac }

    static var brandGradient: LinearGradient {
        LinearGradient(colors: [grape, lilac],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var backgroundGradient: LinearGradient {
        LinearGradient(colors: [paper, paper], startPoint: .top, endPoint: .bottom)
    }
}
