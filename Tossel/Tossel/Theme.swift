//
//  Theme.swift
//  Tossel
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
        case .custom:   return lilac
        }
    }

    /// Icon tile color for a stored element: its type's color, or for a
    /// custom element one picked from its name so it stays the same.
    static func elementColor(_ element: GradeElement) -> Color {
        guard element.category == .custom else { return elementColor(element.category) }
        let palette = [lilac, mint, tangerine, lemon, grape]
        let seed = element.displayName.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
        return palette[seed % palette.count]
    }

    // MARK: Semantic color helpers

    /// By how far up the user's scale the GPA is (3.5 / 3.0 / 2.0 on a 4.0 scale).
    static func gpaColor(_ gpa: Double) -> Color {
        switch gpa / GradeScaleStore.shared.scale.maxPoints {
        case 0.875...:      return mint
        case 0.75..<0.875:  return grape
        case 0.5..<0.75:    return tangerine
        default:            return danger
        }
    }

    /// Grade colour hierarchy, the same everywhere and on any scale: green
    /// at the top of the scale through yellow and orange to red at zero.
    /// No-GPA grades (pass/fail, withdrawn) are lilac; a letter that isn't on
    /// the current scale is muted.
    private static let gradeRamp: [Color] = [
        mint, Color(hex: 0x5FD07A), Color(hex: 0xA6DB55), lemon, Color(hex: 0xFFB13A),
        tangerine, Color(hex: 0xF2562B), Color(hex: 0xDB3B26), danger
    ]

    private static func rampIndex(_ grade: LetterGrade) -> Int {
        Int(((1 - grade.fraction) * Double(gradeRamp.count - 1)).rounded())
    }

    static func letterColor(_ grade: LetterGrade) -> Color {
        switch grade.kind {
        case .noGPA:      return lilac
        case .notOnScale: return muted
        case .graded, .failing: return gradeRamp[rampIndex(grade)]
        }
    }

    /// Text on a grade badge: white on the dark (red) end, ink otherwise.
    static func textOnLetter(_ grade: LetterGrade) -> Color {
        switch grade.kind {
        case .noGPA:      return ink
        case .notOnScale: return white
        case .graded, .failing: return rampIndex(grade) >= gradeRamp.count - 2 ? white : ink
        }
    }

    static func statusColor(_ status: StudyStatus) -> Color {
        switch status {
        case .notStarted: return muted
        case .studying:   return tangerine
        case .submitted:  return grape
        case .done:       return mint
        }
    }
}

// MARK: - Legacy names
//
// UserProfile.swift (kept unchanged during the redesign) still draws its old
// AvatarView with these two. Nothing else should use them.

extension Theme {
    static var accent: Color { grape }

    static var brandGradient: LinearGradient {
        LinearGradient(colors: [grape, lilac],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}
