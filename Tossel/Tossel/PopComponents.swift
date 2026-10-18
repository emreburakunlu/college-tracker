//
//  PopComponents.swift
//  Tossel
//
//  Shared building blocks of the "Pop" design (see Theme.swift for tokens):
//  hard shadow, card, chip, pill button, grade badge, course tile, avatar,
//  tilted hero card, floating "+" button and the floating pill tab bar.
//

import SwiftUI

// MARK: - Hard offset shadow

extension View {
    /// A solid ink copy of `shape` sitting 4 pt right / 4 pt down — no blur.
    /// `pressed` slides it under the view, so a tap reads as pushing the
    /// button into the page.
    func popHardShadow<S: Shape>(_ shape: S, pressed: Bool = false) -> some View {
        let press = pressed ? Theme.HardShadow.offset : 0
        return self
            .offset(x: press, y: press)
            .background(
                shape
                    .fill(Theme.HardShadow.color)
                    .offset(x: Theme.HardShadow.offset, y: Theme.HardShadow.offset)
            )
    }
}

// MARK: - Card

/// White list card with a 2 pt ink border (radius 22).
struct PopCard<Content: View>: View {
    var radius: CGFloat = Theme.Radius.card
    var fill: Color = Theme.white
    var borderColor: Color = Theme.ink
    @ViewBuilder var content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(shape.fill(fill))
            .overlay(shape.strokeBorder(borderColor, lineWidth: Theme.Border.card))
            .contentShape(shape)
    }
}

// MARK: - Tilted hero card

/// Borderless colored card, radius 28, rotated by a few degrees.
struct PopHeroCard<Content: View>: View {
    let fill: Color
    var tilt: Double = 0
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(EdgeInsets(top: 18, leading: 18, bottom: 16, trailing: 18))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.hero, style: .continuous)
                    .fill(fill)
            )
            .rotationEffect(.degrees(tilt))
    }
}

/// The 8 pt rounded progress track used inside hero cards.
struct PopProgressBar: View {
    let fraction: Double
    let track: Color
    let fill: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule()
                    .fill(fill)
                    .frame(width: geo.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}

// MARK: - Chip

/// Rounded selectable chip. Unselected: soft chip fill. Selected: lemon with
/// an ink border.
struct PopChip: View {
    let title: String
    var systemImage: String? = nil
    var isSelected = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.chip, style: .continuous)
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage).font(PopFont.make(size: 13, weight: .bold))
            }
            Text(title).font(PopFont.make(size: 14, weight: .heavy)).lineLimit(1).fixedSize()
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(shape.fill(isSelected ? Theme.lemon : Theme.chip))
        .overlay(shape.strokeBorder(isSelected ? Theme.ink : .clear, lineWidth: Theme.Border.card))
    }
}

/// Small status pill with an icon ("Studying"). White by default.
struct PopStatusPill: View {
    let status: StudyStatus
    var fill: Color = Theme.white

    private var icon: String {
        switch status {
        case .notStarted: return "circle"
        case .studying:   return "clock"
        case .submitted:  return "paperplane.fill"
        case .done:       return "checkmark"
        }
    }

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(PopFont.make(size: 12, weight: .bold))
            Text(status.rawValue).font(PopFont.make(size: 12, weight: .heavy))
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(Capsule().fill(fill))
        .fixedSize()
    }
}

// MARK: - Pill button

/// Primary action: tangerine fill, 2.5 pt ink border, hard ink shadow, fully
/// round. Pressing pushes it into its shadow.
struct PopPillButtonStyle: ButtonStyle {
    var fill: Color = Theme.tangerine
    var foreground: Color = Theme.ink
    var fullWidth = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(PopFont.make(size: fullWidth ? 18 : 17, weight: .heavy))
            .foregroundStyle(foreground)
            .padding(.horizontal, 24)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: fullWidth ? 58 : 52)
            .background(Capsule().fill(fill))
            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: Theme.Border.button))
            .popHardShadow(Capsule(), pressed: configuration.isPressed)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PopPillButtonStyle {
    static var popPill: PopPillButtonStyle { PopPillButtonStyle() }
    static var popPillWide: PopPillButtonStyle { PopPillButtonStyle(fullWidth: true) }
}

// MARK: - Floating "+" button

/// 58 pt tangerine circle with the hard shadow.
struct PopFAB: View {
    var systemImage = "plus"
    var accessibilityLabel = "Add"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 24, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .frame(width: 58, height: 58)
        }
        .buttonStyle(PopFABStyle())
        .accessibilityLabel(accessibilityLabel)
    }
}

private struct PopFABStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Circle().fill(Theme.tangerine))
            .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.Border.button))
            .popHardShadow(Circle(), pressed: configuration.isPressed)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

// MARK: - Grade badge

/// Round badge showing a letter grade in its grade colour (AA green … FF red),
/// or a dash on a soft chip when there's no grade yet.
struct PopGradeBadge: View {
    let grade: LetterGrade?
    /// Override only when the badge sits on a coloured card and must contrast with it.
    var fillOverride: Color? = nil
    var size: CGFloat = 42
    /// Ink ring, for a badge sitting on a colored card.
    var bordered = false

    private var fill: Color { fillOverride ?? grade.map(Theme.letterColor) ?? Theme.chip }
    private var foreground: Color { grade.map(Theme.textOnLetter) ?? Theme.muted }

    var body: some View {
        Text(grade?.rawValue ?? "–")
            .font(PopFont.make(size: size * 0.38, weight: .heavy))
            .foregroundStyle(foreground)
            .frame(width: size, height: size)
            .background(Circle().fill(fill))
            .overlay(Circle().strokeBorder(bordered ? Theme.ink : .clear, lineWidth: Theme.Border.button))
            .accessibilityLabel(grade.map { "Grade \($0.rawValue)" } ?? "No grade yet")
    }
}

// MARK: - Course tile

/// The square code tile: "CENG" over "212" on the course accent.
struct PopCourseTile: View {
    let course: Course
    var fill: Color = Theme.tangerine
    var foreground: Color = Theme.ink
    var size: CGFloat = 50

    var body: some View {
        let lines = course.badgeLines
        VStack(spacing: 0) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                Text(line)
                    .font(PopFont.make(size: index == lines.count - 1 && lines.count > 1 ? 15 : 12,
                                       weight: .heavy))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, 3)
        .frame(width: size, height: size)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous).fill(fill))
        .accessibilityHidden(true)
    }
}

// MARK: - Avatar

/// Lemon (or `fill`) circle with an ink ring: the photo if there is one, else initials,
/// else a person glyph.
struct PopAvatar: View {
    let profile: UserProfile?
    var size: CGFloat = 48
    var fill: Color = Theme.lemon

    var body: some View {
        ZStack {
            Circle().fill(fill)
            if let data = profile?.avatarData, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else if let initials = profile?.initials, !initials.isEmpty {
                Text(initials)
                    .font(PopFont.make(size: size * 0.35, weight: .heavy))
                    .foregroundStyle(Theme.ink)
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: size * 0.42, weight: .bold))
                    .foregroundStyle(Theme.ink)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.Border.button))
    }
}

// MARK: - Floating pill tab bar

enum PopTab: Int, CaseIterable, Identifiable {
    case home, calendar, semesters, settings

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .home:      return "Home"
        case .calendar:  return "Calendar"
        case .semesters: return "Semesters"
        case .settings:  return "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .home:      return "house"
        case .calendar:  return "calendar"
        case .semesters: return "graduationcap"
        case .settings:  return "gearshape"
        }
    }
}

/// Pushed screens whose sketch has no tab bar (the course page) set this so
/// MainTabView hides the bar while they are on screen.
struct PopTabBarHiddenKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

extension View {
    func popTabBarHidden(_ hidden: Bool = true) -> some View {
        preference(key: PopTabBarHiddenKey.self, value: hidden)
    }
}

extension EnvironmentValues {
    /// Height the floating tab bar covers above the bottom safe area, so
    /// floating controls (Home's "+") can sit above it.
    @Entry var popTabBarLift: CGFloat = 0
}

/// Ink pill, 64 pt high. The active tab is a lemon pill with icon + label;
/// the others are white icons only.
struct PopTabBar: View {
    @Binding var selection: PopTab
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 0) {
            ForEach(PopTab.allCases) { tab in
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { selection = tab }
                } label: {
                    item(tab)
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(selection == tab ? .isSelected : [])
            }
        }
        .padding(.horizontal, 8)
        .frame(height: Theme.TabBar.height)
        .background(Capsule().fill(Theme.ink))
    }

    @ViewBuilder
    private func item(_ tab: PopTab) -> some View {
        if selection == tab {
            HStack(spacing: 7) {
                Image(systemName: tab.systemImage).font(.system(size: 19, weight: .bold))
                Text(tab.title)
                    .font(PopFont.make(size: 14, weight: .heavy))
                    .lineLimit(1)
                    .fixedSize()
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .frame(height: 46)
            .background(Capsule().fill(Theme.lemon).matchedGeometryEffect(id: "pill", in: pill))
        } else {
            Image(systemName: tab.systemImage)
                .font(.system(size: 21, weight: .bold))
                .foregroundStyle(Theme.white)
                .frame(width: 46, height: 46)
                .contentShape(Rectangle())
        }
    }
}

// MARK: - Section header

/// "Coming up" style header with an optional trailing action.
struct PopSectionHeader: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).popText(.sectionTitle)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(PopFont.make(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .frame(minHeight: 44)
            }
        }
    }
}

// MARK: - Screen header

/// Muted subtitle over a 34 pt screen title, with an optional trailing
/// control ("Your journey / Semesters  [+ New]").
struct PopScreenHeader<Trailing: View>: View {
    var subtitle: String? = nil
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                if let subtitle {
                    Text(subtitle)
                        .font(PopTextStyle.body.font)
                        .foregroundStyle(Theme.muted)
                }
                Text(title)
                    .popText(.screenTitle)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            trailing()
        }
    }
}

extension PopScreenHeader where Trailing == EmptyView {
    init(subtitle: String? = nil, title: String) {
        self.init(subtitle: subtitle, title: title, trailing: { EmptyView() })
    }
}

// MARK: - Outline pill / circle buttons

/// White pill with a 2 pt ink border ("+ New", "Edit course").
struct PopOutlinePill: View {
    let title: String
    var systemImage: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage).font(.system(size: 13, weight: .heavy))
            }
            Text(title).font(PopFont.make(size: 14, weight: .heavy))
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(Capsule().fill(Theme.white))
        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: Theme.Border.card))
        .contentShape(Capsule())
    }
}

/// 40 pt white circle with an ink border, inside a 44 pt tap target.
struct PopCircleIcon: View {
    let systemImage: String
    var dimmed = false

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 15, weight: .heavy))
            .foregroundStyle(Theme.ink)
            .frame(width: 40, height: 40)
            .background(Circle().fill(Theme.white))
            .overlay(Circle().strokeBorder(Theme.ink, lineWidth: Theme.Border.card))
            .opacity(dimmed ? 0.35 : 1)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }
}

// MARK: - Section label

/// "LOOK & FEEL" — small heavy muted caps above a settings card.
struct PopSectionLabel: View {
    let title: String

    var body: some View {
        Text(title.uppercased())
            .font(PopFont.make(size: 13, weight: .heavy))
            .tracking(13 * 0.08)
            .foregroundStyle(Theme.muted)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Toggle

/// 52×30 switch with an ink border: mint with the knob right when on.
struct PopToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { configuration.isOn.toggle() }
        } label: {
            HStack {
                configuration.label
                Spacer(minLength: 12)
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule().fill(configuration.isOn ? Theme.mint : Theme.chip)
                    Circle().fill(Theme.ink).frame(width: 22, height: 22).padding(2)
                }
                .frame(width: 52, height: 30)
                .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: Theme.Border.card))
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

extension ToggleStyle where Self == PopToggleStyle {
    static var pop: PopToggleStyle { PopToggleStyle() }
}

// MARK: - Labeled text field

/// "YOUR NAME" label over a 50 pt white field with an ink border.
struct PopTextField: View {
    let label: String
    var placeholder = ""
    @Binding var text: String
    var capitalization: TextInputAutocapitalization = .words
    var keyboard: UIKeyboardType = .default

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label.uppercased())
                .font(PopFont.make(size: 13, weight: .heavy))
                .tracking(13 * 0.04)
                .foregroundStyle(Theme.muted)
            TextField(placeholder, text: $text)
                .font(PopFont.make(size: 17, weight: .bold))
                .foregroundStyle(Theme.ink)
                .textInputAutocapitalization(capitalization)
                .autocorrectionDisabled()
                .keyboardType(keyboard)
                .padding(.horizontal, 16)
                .frame(height: 50)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.white))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Theme.ink, lineWidth: Theme.Border.card))
                .accessibilityLabel(label)
        }
    }
}

// MARK: - Course row

/// Course list row: accent code tile, name, credits + standing, grade badge.
/// Used on Home and on a semester's page.
struct PopCourseRow: View {
    let course: Course
    let accentIndex: Int

    var body: some View {
        PopCard {
            HStack(spacing: 12) {
                PopCourseTile(course: course,
                              fill: Theme.courseAccent(accentIndex),
                              foreground: Theme.onAccent(accentIndex))
                VStack(alignment: .leading, spacing: 3) {
                    Text(course.name.isEmpty ? course.displayCode : course.name)
                        .popText(.cardTitle)
                        .lineLimit(1)
                    Text(meta).popText(.caption).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                PopGradeBadge(grade: course.letterGrade)
            }
            .padding(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
        }
        .accessibilityElement(children: .combine)
    }

    /// "3 credits · avg 72%", "4 credits · 84 pts", or a nudge when nothing
    /// is graded yet.
    private var meta: String {
        let credits = "\(course.credit.trimmedString) credit\(course.credit == 1 ? "" : "s")"
        guard let avg = course.currentAverage else { return "\(credits) · tap to see grades" }
        return course.usesDirectSum
            ? "\(credits) · \(avg.trimmedString) pts"
            : "\(credits) · avg \(avg.trimmedString)%"
    }
}
