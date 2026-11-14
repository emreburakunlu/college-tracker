//
//  GradeRevealView.swift
//  Tossel
//
//  The celebration shown after a letter grade is saved: the grade on a big
//  tilted badge, the course's semester GPA, confetti and a success haptic.
//  Sketch: PopReveal.dc.html. Turned off with Settings › Confetti & haptics.
//

import SwiftUI
import SwiftData

// MARK: - Trigger

/// CourseFormView reports newly saved letter grades here; MainTabView
/// presents the reveal once the form sheet has gone.
@Observable
final class GradeRevealCenter {
    static let shared = GradeRevealCenter()
    var course: Course?

    /// Call after saving. Does nothing when the grade didn't change or the
    /// celebration is switched off.
    func gradeSaved(on course: Course, previous: String?) {
        guard let raw = course.letterGradeRaw, raw != previous, Haptics.enabled else { return }
        // Wait for the form sheet to finish dismissing; a full-screen cover
        // can't be presented from under a sheet that is still on screen.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.course = course
        }
    }
}

// MARK: - View

struct GradeRevealView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let course: Course

    @State private var appeared = false

    private var grade: LetterGrade? { course.letterGrade }
    private var celebrates: Bool { grade.map { !$0.isFailing } ?? false }

    var body: some View {
        ZStack {
            Theme.grape.ignoresSafeArea()
            if celebrates {
                ConfettiView(animated: !reduceMotion)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
            }

            VStack(spacing: 18) {
                Spacer(minLength: 40)
                Text(overline)
                    .font(PopFont.make(size: 14, weight: .heavy))
                    .tracking(14 * 0.1)
                    .foregroundStyle(Theme.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(Theme.white.opacity(0.18)))

                Text(grade?.rawValue ?? "–")
                    .font(PopFont.make(size: 104, weight: .heavy))
                    .tracking(104 * -0.04)
                    .foregroundStyle(grade.map(Theme.textOnLetter) ?? Theme.ink)
                    .frame(width: 220, height: 220)
                    .background(Circle().fill(grade.map(Theme.letterColor) ?? Theme.lemon))
                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 4))
                    .background(Circle().fill(Theme.ink).offset(x: 6, y: 6))
                    .rotationEffect(.degrees(-5))
                    .scaleEffect(appeared || reduceMotion ? 1 : 0.4)
                    .opacity(appeared || reduceMotion ? 1 : 0)
                    .accessibilityHidden(true)

                Text(headline)
                    .font(PopFont.make(size: 46, weight: .heavy))
                    .tracking(46 * -0.03)
                    .foregroundStyle(Theme.white)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
                    .padding(.top, 10)
                    .accessibilityAddTraits(.isHeader)
                Text(message)
                    .font(PopFont.make(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.white)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 290)

                gpaPill.padding(.top, 6)
                Spacer(minLength: 20)

                Button("Nice!") { dismiss() }
                    .buttonStyle(PopPillButtonStyle(fill: Theme.lemon, fullWidth: true))
                ShareLink(item: shareText) {
                    Text("Share this")
                        .font(PopFont.make(size: 15, weight: .heavy))
                        .foregroundStyle(Theme.white)
                        .frame(minHeight: 44)
                        .padding(.horizontal, 14)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.55).delay(0.1)) { appeared = true }
            if celebrates { Haptics.success() }
        }
    }

    // MARK: Copy

    /// "EE210 · DIGITAL LOGIC"
    private var overline: String {
        [course.code, course.name].filter { !$0.isEmpty }.joined(separator: " · ").uppercased()
    }

    private var headline: String {
        guard let grade else { return "Saved" }
        if grade.isPassFail { return ["S", "P"].contains(grade.rawValue.uppercased()) ? "Passed!" : "Marked \(grade.rawValue)" }
        if grade.isFailing || !grade.isOnScale { return "It's \(grade.rawValue)." }
        // "an A", "an F", "an S"; "a B"
        let article = "AEFHILMNORSX".contains(grade.rawValue.uppercased().first ?? " ") ? "an" : "a"
        return "You got \(article) \(grade.rawValue)!"
    }

    private var message: String {
        guard let grade else { return "" }
        if grade.isPassFail { return "This one doesn't change your GPA." }
        if !grade.isOnScale { return "That letter isn't on your grade scale, so it isn't in your GPA." }
        if grade.isFailing { return "That one's done. The next one is a fresh start." }
        let pts = grade.points.gpaString
        if grade.isTop { return "That's a perfect \(pts) for this course." }
        switch grade.fraction {
        case 0.85...: return "\(pts) points — one step from the top."
        case 0.7...:  return "A solid \(pts) for this course."
        case 0.45...: return "\(pts) points. It's in the bag."
        default:      return "\(pts) points — a pass is a pass."
        }
    }

    @ViewBuilder
    private var gpaPill: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark")
                .font(.system(size: 15, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .frame(width: 34, height: 34)
                .background(Circle().fill(Theme.mint))
            Text(gpaLine)
                .font(PopFont.make(size: 15, weight: .heavy))
                .foregroundStyle(Theme.ink)
        }
        .padding(.leading, 10)
        .padding(.trailing, 18)
        .padding(.vertical, 8)
        .background(Capsule().fill(Theme.white))
        .accessibilityElement(children: .combine)
    }

    private var gpaLine: String {
        guard let gpa = course.semester?.gpa else { return "No term GPA yet" }
        return "Term GPA \(gpa.gpaString)"
    }

    private var shareText: String {
        let name = course.name.isEmpty ? course.displayCode : "\(course.displayCode) \(course.name)"
        return "I got \(grade?.rawValue ?? "my grade") in \(name)!"
    }
}

// MARK: - Confetti

/// Pop-colored pieces drifting down. Static (as in the sketch) when Reduce
/// Motion is on.
private struct ConfettiView: View {
    let animated: Bool

    private struct Piece {
        let x: CGFloat, delay: Double, speed: Double, size: CGFloat
        let round: Bool, color: Color, spin: Double, sway: CGFloat
    }

    private let pieces: [Piece] = {
        let colors = [Theme.lemon, Theme.mint, Theme.tangerine, Theme.white]
        var rng = SystemRandomNumberGenerator()
        return (0..<34).map { i in
            Piece(x: .random(in: 0...1, using: &rng),
                  delay: .random(in: 0...2.5, using: &rng),
                  speed: .random(in: 0.12...0.22, using: &rng),
                  size: .random(in: 12...18, using: &rng),
                  round: i % 3 == 0,
                  color: colors[i % colors.count],
                  spin: .random(in: -200...200, using: &rng),
                  sway: .random(in: 8...24, using: &rng))
        }
    }()

    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation(paused: !animated)) { context in
            Canvas { gc, size in
                let t = animated ? context.date.timeIntervalSince(start) : 1.2
                for p in pieces {
                    // Fall from above the top, loop back when off the bottom.
                    let progress = ((t - p.delay) * p.speed).truncatingRemainder(dividingBy: 1.15)
                    guard animated ? t > p.delay : true else { continue }
                    let y = (animated ? progress : p.delay / 2.5 * 0.7) * size.height * 1.15 - 30
                    let x = p.x * size.width + sin(t * 2 + p.x * 10) * p.sway
                    var piece = gc
                    piece.translateBy(x: x, y: y)
                    piece.rotate(by: .degrees(p.spin * t))
                    let rect = p.round
                        ? CGRect(x: -p.size / 2, y: -p.size / 2, width: p.size, height: p.size)
                        : CGRect(x: -p.size / 3, y: -p.size * 0.8, width: p.size * 0.66, height: p.size * 1.6)
                    let path = p.round
                        ? Path(ellipseIn: rect)
                        : Path(roundedRect: rect, cornerRadius: 4)
                    piece.fill(path, with: .color(p.color))
                }
            }
        }
    }
}
