//
//  LegacyComponents.swift
//  CollegeTracker
//
//  Pre-Pop shared components, moved here unchanged from the old Theme.swift.
//  Screens that have not been redesigned yet still use them; they resolve
//  their colors through the legacy names in Theme.swift. Delete each one
//  once its last screen has moved to PopComponents.swift.
//

import SwiftUI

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
