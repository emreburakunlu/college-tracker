//
//  SplashView.swift
//  Tossel
//
//  Opening screen. The Pop Cap is thrown up from below the screen, hangs at the
//  top of its arc while confetti fires from both edges, drops, lands with a squash
//  and bounces twice, then the wordmark pops in. Tap anywhere to skip.
//
//  Everything is a pure function of elapsed time `t` (see `Motion`); the numbers
//  are ported from docs/design/splash/splash-reference.html. With Reduce Motion
//  on, it shows the finished frame for a moment.
//
//  Debug builds: launch with `-skipSplash YES` to go straight to the app.
//

import SwiftUI
import UIKit

struct SplashView: View {
    var onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start: Date?
    @State private var confetti = ConfettiPiece.burst()
    @State private var finished = false

    static let total: Double = 3.3
    static let reducedMotionTotal: Double = 1.4

    var body: some View {
        GeometryReader { geo in
            let motion = Motion(size: geo.size)
            TimelineView(.animation(paused: reduceMotion)) { timeline in
                let t = reduceMotion ? 10 : max(0, start.map { timeline.date.timeIntervalSince($0) } ?? 0)
                let pose = motion.pose(at: t)

                ZStack {
                    Theme.grape

                    if !reduceMotion {
                        Canvas { ctx, _ in
                            let bt = t - motion.riseT
                            guard bt > 0 else { return }
                            for piece in confetti {
                                piece.draw(in: &ctx, t: bt - piece.delay, origin: piece.origin(in: geo.size))
                            }
                        }
                        .allowsHitTesting(false)
                    }

                    PopCapGraphic(tasselAngle: pose.tassel)
                        .frame(width: motion.capSide, height: motion.capSide)
                        .scaleEffect(x: 1 + pose.squash, y: 1 - pose.squash,
                                     anchor: UnitPoint(x: 0.5, y: 0.74))
                        .rotationEffect(.degrees(pose.rotation))
                        .position(pose.center)

                    wordmark(t: t, motion: motion, width: geo.size.width)
                }
            }
        }
        .ignoresSafeArea()
        .statusBarHidden(true)
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tossel")
        // The clock starts when the first frame is on screen, not when the view is created.
        .onAppear { start = Date() }
        .task { await run(motion: Motion(size: UIScreen.main.bounds.size)) }
    }

    // MARK: Wordmark

    private func wordmark(t: Double, motion: Motion, width: CGFloat) -> some View {
        let u = t - (motion.landT - 0.05)
        let pop = u <= 0 ? 0 : 1 - exp(-7 * u) * cos(12 * u)           // springy overshoot
        let tag = max(0, min(1, (u - 0.2) * 5))

        // Ink outline (7 pt) built from offset copies, then the hard shadow behind it.
        let ring: [CGSize] = (0..<16).map {
            let a = Double($0) / 16 * 2 * .pi
            return CGSize(width: cos(a) * 3.5, height: sin(a) * 3.5)
        }
        let title = ZStack {
            Text("Tossel").offset(x: 4, y: 4)
            ForEach(0..<ring.count, id: \.self) { Text("Tossel").offset(ring[$0]) }
        }
        .foregroundStyle(Theme.ink)
        .overlay(Text("Tossel").foregroundStyle(.white))
        .font(PopFont.make(size: 62, weight: .heavy))
        .tracking(-1.9)
        .rotationEffect(.degrees(-2))
        .scaleEffect(0.55 + 0.45 * pop)
        .opacity(min(1, max(0, u * 8)))

        return ZStack {
            title.position(x: width / 2, y: motion.wordY - 14)
            Text("COURSES · GRADES · GPA")
                .font(PopFont.make(size: 13, weight: .heavy))
                .tracking(1.4)
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .frame(height: 30)
                .background(Capsule().fill(.white.opacity(0.18)))
                .opacity(tag)
                .position(x: width / 2, y: motion.wordY + 40 + (1 - tag) * 8)
        }
    }

    // MARK: Cap choreography

    struct Pose {
        var center: CGPoint
        var rotation: Double   // degrees
        var squash: CGFloat    // + = wider/flatter
        var tassel: Double     // degrees
    }

    /// Layout and physics for one screen size; one gravity for everything the cap does.
    struct Motion {
        let size: CGSize
        let G = 1900.0
        let capSide: CGFloat
        let launch, apex, ground: CGPoint
        let wordY: CGFloat
        let vy0, riseT, fallT, landT, vImpact, omega: Double
        let bounces: [(t0: Double, d: Double, v: Double)]
        let impacts: [(t: Double, k: Double)]

        init(size: CGSize) {
            self.size = size
            let w = size.width, h = size.height
            capSide = min(w * 0.78, 330)
            launch = CGPoint(x: w * 0.42, y: h + capSide * 0.6)
            apex = CGPoint(x: w * 0.50, y: h * 0.40)
            ground = CGPoint(x: w * 0.52, y: h * 0.82)
            wordY = h * 0.58
            vy0 = (2 * G * Double(launch.y - apex.y)).squareRoot()
            riseT = vy0 / G
            fallT = (2 * Double(ground.y - apex.y) / G).squareRoot()
            landT = riseT + fallT
            vImpact = G * fallT
            omega = (720 - 8 + 40) / landT

            var bs: [(t0: Double, d: Double, v: Double)] = []
            var ims: [(t: Double, k: Double)] = [(landT, 1)]
            var v = vImpact * 0.32, t0 = landT
            while v > 50 {
                let d = 2 * v / G
                bs.append((t0, d, v))
                t0 += d
                ims.append((t0, v / vImpact))
                v *= 0.32
            }
            bounces = bs
            impacts = ims
        }

        func pose(at t: Double) -> Pose {
            var cx: Double, cy: Double
            if t < riseT {
                cx = Double(launch.x) + Double(apex.x - launch.x) * (t / riseT)
                cy = Double(launch.y) - (vy0 * t - 0.5 * G * t * t)
            } else if t < landT {
                let tau = t - riseT
                cx = Double(apex.x) + Double(ground.x - apex.x) * min(1, tau / fallT)
                cy = Double(apex.y) + 0.5 * G * tau * tau
            } else {
                cx = Double(ground.x); cy = Double(ground.y)
                for b in bounces {
                    let u = t - b.t0
                    if u >= 0 && u < b.d { cy -= b.v * u - 0.5 * G * u * u }
                }
            }

            let rotation = t < landT
                ? -40 + omega * t
                : 712 + 3 * exp(-6 * (t - landT)) * sin(14 * (t - landT))

            var squash = 0.0
            for im in impacts {
                let d = t - im.t
                if d >= 0 { squash += 0.13 * im.k * exp(-9 * d) * cos(16 * d) }
            }

            let tassel = 18 * sin(12 * t) * exp(-4 * max(0, t - landT))
            return Pose(center: CGPoint(x: cx, y: cy), rotation: rotation,
                        squash: CGFloat(squash), tassel: tassel)
        }
    }

    // MARK: Flow

    @MainActor private func run(motion: Motion) async {
        if reduceMotion {
            try? await Task.sleep(for: .seconds(Self.reducedMotionTotal))
            finish()
            return
        }
        try? await Task.sleep(for: .seconds(motion.riseT))
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        try? await Task.sleep(for: .seconds(motion.fallT))
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        try? await Task.sleep(for: .seconds(max(0, Self.total - motion.landT)))
        finish()
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        onFinish()
    }
}

// MARK: - The Pop Cap, drawn from the app icon's geometry (1024-unit square)

struct PopCapGraphic: View {
    /// Swing of the tassel in degrees, about where it hangs off the board.
    var tasselAngle: Double = 0

    var body: some View {
        Canvas { ctx, size in
            let s = size.width / 1024
            ctx.scaleBy(x: s, y: s)

            let ink = Theme.ink
            let line = StrokeStyle(lineWidth: 26, lineCap: .round, lineJoin: .round)

            var base = Path()
            base.move(to: CGPoint(x: 328, y: 553))
            base.addLine(to: CGPoint(x: 328, y: 696))
            base.addQuadCurve(to: CGPoint(x: 697, y: 696), control: CGPoint(x: 512, y: 809))
            base.addLine(to: CGPoint(x: 697, y: 553))

            var board = Path()
            board.move(to: CGPoint(x: 512, y: 256))
            board.addLine(to: CGPoint(x: 881, y: 445))
            board.addLine(to: CGPoint(x: 512, y: 635))
            board.addLine(to: CGPoint(x: 143, y: 445))
            board.closeSubpath()

            // Hard offset shadow (same 26-unit offset as the icon).
            var shadow = ctx
            shadow.translateBy(x: 26, y: 26)
            for p in [base, board] {
                shadow.fill(p, with: .color(ink))
                shadow.stroke(p, with: .color(ink), style: line)
            }

            ctx.fill(base, with: .color(Theme.tangerine))
            ctx.stroke(base, with: .color(ink), style: line)
            ctx.fill(board, with: .color(Theme.lemon))
            ctx.stroke(board, with: .color(ink), style: line)

            // Tassel: swings about the point where it meets the board.
            var tassel = ctx
            tassel.translateBy(x: 809, y: 486)
            tassel.rotate(by: .degrees(tasselAngle))
            tassel.translateBy(x: -809, y: -486)

            var cord = Path()
            cord.move(to: CGPoint(x: 809, y: 486))
            cord.addLine(to: CGPoint(x: 809, y: 681))
            tassel.stroke(cord, with: .color(ink), style: line)

            let bead = Path(ellipseIn: CGRect(x: 809 - 41, y: 722 - 41, width: 82, height: 82))
            tassel.fill(bead, with: .color(Theme.mint))
            tassel.stroke(bead, with: .color(ink), style: line)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Confetti

struct ConfettiPiece {
    enum Kind { case dot, tile, pill, badge }

    let fromLeft: Bool
    let yJitter: CGFloat
    let angle: Double        // launch direction, radians (screen coordinates)
    let speed: Double        // pt/s
    let size: CGFloat
    let kind: Kind
    let letter: String
    let color: Color
    let spin: Double         // rad/s
    let flip: Double         // rad/s, makes the paper "turn over" as it falls
    let phase: Double
    let delay: Double
    let life: Double

    static func burst(count: Int = 110) -> [ConfettiPiece] {
        let palette: [Color] = [Theme.lemon, Theme.mint, Theme.tangerine, .white, Theme.lilac, Theme.lemon, Theme.tangerine]
        let kinds: [Kind] = [.dot, .dot, .dot, .tile, .tile, .tile, .pill, .pill, .pill, .badge, .badge]
        let scaleLetters = LetterGrade.allCases.filter { $0.kind == .graded }.map(\.rawValue)
        let top = Array(scaleLetters.prefix(4))
        let letters = top.isEmpty ? ["A"] : [top[0]] + top
        return (0..<count).map { i in
            let left = i % 2 == 0
            let a = Double.random(in: 32...78)
            let kind = kinds.randomElement()!
            return ConfettiPiece(
                fromLeft: left,
                yJitter: CGFloat.random(in: -70...70),
                angle: (left ? -a : -(180 - a)) * .pi / 180,
                speed: Double.random(in: 650...1300),
                size: kind == .badge ? CGFloat.random(in: 26...32) : CGFloat.random(in: 9...15),
                kind: kind,
                letter: letters.randomElement()!,
                color: palette.randomElement()!,
                spin: Double.random(in: -7...7) * (kind == .badge ? 0.5 : 1),
                flip: Double.random(in: 4...10),
                phase: Double.random(in: 0...(2 * .pi)),
                delay: Double.random(in: 0...0.22),
                life: Double.random(in: 2.4...3.0)
            )
        }
    }

    func origin(in size: CGSize) -> CGPoint {
        CGPoint(x: fromLeft ? -10 : size.width + 10, y: size.height * 0.64 + yJitter)
    }

    func draw(in ctx: inout GraphicsContext, t: Double, origin: CGPoint) {
        guard t > 0, t < life else { return }

        let drag = 1.6, gravity = 620.0
        let k = (1 - exp(-drag * t)) / drag
        let sway = sin(t * 5 + phase) * 10 * min(1, t)
        let x = Double(origin.x) + cos(angle) * speed * k + sway
        let y = Double(origin.y) + sin(angle) * speed * k + (gravity / drag) * (t - k)

        let fade = min(1, (life - t) / 0.6)
        let pop = min(1, t / 0.05)
        let turn = (kind == .tile || kind == .pill) ? max(0.35, abs(cos(flip * t + phase))) : 1

        var c = ctx
        c.opacity = fade
        c.translateBy(x: x, y: y)
        c.rotate(by: .radians(spin * t + phase))
        c.scaleBy(x: pop, y: pop * turn)

        let s = size
        let path: Path
        switch kind {
        case .dot:
            path = Path(ellipseIn: CGRect(x: -s * 0.42, y: -s * 0.42, width: s * 0.84, height: s * 0.84))
        case .tile:
            path = Path(roundedRect: CGRect(x: -s * 0.4, y: -s * 0.4, width: s * 0.8, height: s * 0.8), cornerRadius: s * 0.2)
        case .pill:
            path = Path(roundedRect: CGRect(x: -s * 0.8, y: -s * 0.28, width: s * 1.6, height: s * 0.56), cornerRadius: s * 0.28)
        case .badge:
            path = Path(ellipseIn: CGRect(x: -s * 0.5, y: -s * 0.5, width: s, height: s))
        }

        let off: CGFloat = kind == .badge ? 3 : 2
        c.fill(path.offsetBy(dx: off, dy: off), with: .color(Theme.ink))
        c.fill(path, with: .color(color))
        c.stroke(path, with: .color(Theme.ink),
                 style: StrokeStyle(lineWidth: kind == .badge ? 2.2 : 1.8, lineJoin: .round))

        if kind == .badge {
            let text = Text(letter).font(PopFont.make(size: s * 0.42, weight: .heavy)).foregroundStyle(Theme.ink)
            c.draw(text, at: CGPoint(x: 0, y: s * 0.02), anchor: .center)
        }
    }
}

#Preview {
    SplashView(onFinish: {})
}
