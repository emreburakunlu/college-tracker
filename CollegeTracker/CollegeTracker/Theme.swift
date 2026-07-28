//
//  Theme.swift
//  CollegeTracker
//
//  Design system — Gentler Streak-inspired:
//  light card-on-background layout, circular progress rings, capsule pills.
//

import SwiftUI

// MARK: - Design tokens

enum Theme {

    // Brand
    static let accent  = Color(red: 0.36, green: 0.36, blue: 0.86)
    static let accent2 = Color(red: 0.55, green: 0.35, blue: 0.90)

    // Surfaces
    static let background = Color(UIColor.systemGroupedBackground)
    static let card       = Color(UIColor.systemBackground)

    // Metric ring colours (matching reference palette)
    static let ringCumulative = Color(red: 0.36, green: 0.36, blue: 0.86)  // indigo
    static let ringTerm       = Color(red: 0.20, green: 0.76, blue: 0.34)  // green
    static let ringCredits    = Color(red: 0.32, green: 0.58, blue: 0.94)  // sky blue

    static var brandGradient: LinearGradient {
        LinearGradient(colors: [accent, accent2],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    // MARK: Semantic colour helpers

    static func gpaColor(_ gpa: Double) -> Color {
        switch gpa {
        case 3.5...:    return ringTerm   // green  – excellent
        case 3.0..<3.5: return accent     // indigo – good
        case 2.0..<3.0: return .orange    // orange – average
        default:         return .red      // red    – at risk
        }
    }

    static func letterColor(_ grade: LetterGrade) -> Color { gpaColor(grade.points) }

    static func statusColor(_ status: StudyStatus) -> Color {
        switch status {
        case .notStarted: return .secondary
        case .studying:   return .orange
        case .done:       return .green
        }
    }

    static func scoreColor(_ score: Double) -> Color {
        switch score {
        case 85...:   return ringTerm
        case 70..<85: return accent
        case 55..<70: return .orange
        default:      return .red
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
    private var color: Color { gpa.map(Theme.gpaColor) ?? .secondary }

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

// MARK: - AppCard  (white rounded rectangle with shadow)

struct AppCard<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        content()
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: .black.opacity(0.07), radius: 8, x: 0, y: 3)
    }
}

// MARK: - LetterBadge

struct LetterBadge: View {
    let grade: LetterGrade?
    var body: some View {
        Text(grade?.rawValue ?? "—")
            .font(.subheadline.weight(.bold))
            .monospaced()
            .foregroundStyle(.white)
            .frame(minWidth: 38)
            .padding(.vertical, 5)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(grade.map(Theme.letterColor) ?? Color.secondary)
            )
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
