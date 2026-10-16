# Tossel opening screen — implementation spec

Put both in `docs/design/splash/`.

The reference HTML is the approved animation. It is a canvas replica, and its JavaScript is the exact math to
port. Open it in a browser to see the target. Where this document and the HTML disagree, the HTML wins.

## Task

Rewrite `Tossel/Tossel/SplashView.swift` so it matches the reference. An earlier, never-built draft is in that
file; replace its contents (keep `PopCapGraphic`, it is correct). `TosselApp.swift` is already wired
logic. Everything is a pure function of elapsed time `t`, driven by `TimelineView(.animation)` and drawn with
iPhone 17 simulator, and compare against the reference at t = 0.4, 0.86, 1.2, 1.47, 2.0, 3.3 s.

## Look

- Full-bleed `Theme.grape` background (same as the grade reveal and the Light app icon).
- The cap is `PopCapGraphic` (icon geometry, ink outline 26/1024, hard shadow offset 26/1024).
- Hide the status bar while the splash shows (`.statusBarHidden(true)` on the splash).
- Font: everything goes through `PopFont.make(size:weight:)`. The design font is Bricolage Grotesque 800 / 600;
  until the font files are bundled this resolves to SF Pro Rounded heavy. Do not hard-code a font name.

## Timing and physics (points, seconds, one gravity for the cap)

```
G        = 1900                       // pt/s²
capSide  = min(width * 0.78, 330)     // side of the 1024-unit square the cap is drawn in
launch   = (w*0.42, h + capSide*0.6)  // below the screen
apex     = (w*0.50, h*0.40)           // top of the throw, middle of the screen
ground   = (w*0.52, h*0.82)           // landing point
wordY    = h*0.58

vy0   = sqrt(2*G*(launch.y - apex.y))
riseT = vy0 / G                       // ≈ 0.86 s on a 390x844 screen
fallT = sqrt(2*(ground.y - apex.y) / G)   // ≈ 0.61 s
landT = riseT + fallT                 // ≈ 1.47 s
vImpact = G * fallT
total = 3.3                           // then fade the splash out over 0.45 s
```

Position
- t < riseT: `x = launch.x + (apex.x-launch.x)*(t/riseT)`, `y = launch.y - (vy0*t - 0.5*G*t²)`.
- riseT ≤ t < landT: `τ = t-riseT`, `x = apex.x + (ground.x-apex.x)*min(1, τ/fallT)`, `y = apex.y + 0.5*G*τ²`.
- t ≥ landT: `x = ground.x`, `y = ground.y` minus bounce offset. Bounces: restitution 0.32.
  Start `v = vImpact*0.32`, `t0 = landT`; while `v > 50`: duration `d = 2v/G`, during `[t0, t0+d)` offset
  `= v*u - 0.5*G*u²` (u = t - t0, y goes up by that); then `t0 += d`, `v *= 0.32`.

Rotation (degrees)
- Airborne (t < landT): `-40 + ω*t`, with `ω = (720 - 8 + 40) / landT` (two full turns, ends at the icon's −8° tilt, i.e. 712°).
- Landed: `712 + 3*exp(-6u)*sin(14u)`, u = t − landT.

Squash (scale x by 1+s, y by 1−s, anchor `UnitPoint(x: 0.5, y: 0.74)`, applied before rotation)
- Impacts: `(landT, k=1)` and, for each bounce, `(its end time, k = v/vImpact)`.
- `s = Σ over impacts with Δ = t - impactTime ≥ 0 of 0.13*k*exp(-9Δ)*cos(16Δ)`.

Tassel angle (degrees, rotates about (809,486) in the 1024 space): `18*sin(12t)*exp(-4*max(0, t-landT))`.

## Confetti

Fires at `t = riseT` (when the cap hangs at the apex). Local time per piece: `pt = t - riseT - piece.delay`.
Draw only while `0 < pt < life`. 110 pieces, regenerated randomly each launch, alternating left/right (`i % 2`).

Per piece, random at creation:
- origin: `x = -10` (left) or `width+10` (right), `y = h*0.64 + random(-70...70)`
- launch angle `a = random(32...78)` degrees above horizontal, pointing inward: left `-a`, right `-(180-a)` (screen coords, y down)
- `speed` 650...1300, `delay` 0...0.22, `life` 2.4...3.0, `phase` 0...2π, `flip` 4...10 rad/s
- `kind` picked uniformly from `[dot,dot,dot, tile,tile,tile, pill,pill,pill, badge,badge]`
- `color` picked uniformly from `[lemon, mint, tangerine, white, lilac, lemon, tangerine]` (no grape)
- badge letter from `[AA, AA, BA, BB, CB, S]`
- `size`: badge 26...32, others 9...15
- `spin` −7...7 rad/s (halved for badges)

Motion (drag d = 1.6, g = 620):
```
k  = (1 - exp(-d*pt)) / d
x  = ox + cos(angle)*speed*k + sin(pt*5 + phase)*10*min(1, pt)
y  = oy + sin(angle)*speed*k + (g/d)*(pt - k)
fade = min(1, (life - pt)/0.6);  pop = min(1, pt/0.05)
turn = (tile or pill) ? max(0.35, |cos(flip*pt + phase)|) : 1
transform: translate(x,y), rotate(spin*pt + phase), scale(x: pop, y: pop*turn)
```

Shapes (all get the Pop look: ink outline + hard ink shadow, no blur). `s = size`. Shadow offset: 3 for badges, else 2,
drawn first as the same path translated by (off, off) filled ink; then the fill; then the ink outline.
Outline width: 2.2 badge, 1.8 others, round joins.
- dot: circle radius `0.42*s`
- tile: rounded square `0.8*s`, corner radius `0.2*s`
- pill: capsule `1.6*s` × `0.56*s` (radius `0.28*s`)
- badge: circle radius `0.5*s`, grade letter centered, ink, 800 weight, font size `0.42*s`

## Wordmark and tagline

`u = t - (landT - 0.05)`; `pop = u <= 0 ? 0 : 1 - exp(-7u)*cos(12u)`; `tag = clamp((u - 0.2)*5, 0, 1)`.

- "Tossel": size 62, weight 800 (heavy), tracking −1.9 pt (≈ −0.03 em), centered at `(w/2, wordY - 14)`,
  rotated −2°, scale `0.55 + 0.45*pop`, opacity `clamp(u*8, 0, 1)`.
  Look: white fill; 7 pt ink stroke round-joined behind it; ink copy offset (4, 4) behind that (hard shadow).
- Tagline "COURSES · GRADES · GPA": size 13, weight 800, tracking 1.4, white, centered at `(w/2, wordY + 40)`
  plus `(1 - tag)*8` pt downward offset, opacity `tag`. Pill behind it: height 30, fully rounded, 14 pt horizontal
  padding, fill `white @ 18%` (the same as the overline pill on `GradeRevealView`).
  SwiftUI is simplest here: `Text(...).tracking(1.4).padding(.horizontal, 14).frame(height: 30).background(Capsule().fill(.white.opacity(0.18)))`.

## Behaviour

- Tap anywhere skips (finish immediately).
- Haptics: medium impact at `riseT`; rigid impact at `landT`; soft impact at each bounce end if you like (optional).
- Reduce Motion: show the settled final frame (cap resting at `ground`, 712° rotation, wordmark and tagline fully in, no confetti) for 1.4 s, then finish.
- Shown on every cold launch, over the app; fade out with `.easeOut(0.45)` when done.
- Debug: `-skipSplash YES` skips it (already implemented in `TosselApp.swift`; `-popGallery YES` also skips).

## Acceptance

Builds with no new warnings, no dependencies; at t = 0.86 the cap is stopped mid-screen with confetti starting from
both edges; at ≈1.47 s it hits the bottom area and bounces twice; wordmark pops in on landing; total ≈ 3.3 s; tap skips.
