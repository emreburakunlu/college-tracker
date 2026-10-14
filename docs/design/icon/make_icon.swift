//
//  make_icon.swift — draws the Pop app icon (light, dark, tinted) at 1024×1024.
//
//  Run:  swift docs/design/icon/make_icon.swift CollegeTracker/CollegeTracker/Assets.xcassets/AppIcon.appiconset
//  The badge text uses SF Pro Rounded Heavy, like PopFont.make; change the font there
//  if the app moves to Bricolage Grotesque.
//
import AppKit
import CoreText

// Pop palette
func c(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}
let ink = c(0x1A1530), grape = c(0x7B4DFF), lemon = c(0xFFD23F), mint = c(0x27C28A),
    tangerine = c(0xFF7A2F), white = c(0xFFFFFF), lilac = c(0xB9A3FF)

enum Variant { case light, dark, tinted }

func render(_ v: Variant, to path: String) {
    let size = 1024
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!   // opaque: the App Store rejects icons with alpha
    // Flip to top-left origin like the sketches.
    ctx.translateBy(x: 0, y: CGFloat(size)); ctx.scaleBy(x: 1, y: -1)

    let bg: CGColor, badge: CGColor, outline: CGColor, shadow: CGColor, text: CGColor
    var confetti: [CGColor]
    switch v {
    case .light:
        bg = grape; badge = lemon; outline = ink; shadow = ink; text = ink
        confetti = [lemon, mint, tangerine, white, mint]
    case .dark:
        bg = ink; badge = lemon; outline = c(0x0D0A1C); shadow = grape; text = ink
        confetti = [lemon, mint, tangerine, lilac, mint]
    case .tinted:
        // iOS tints by luminance: greys on black.
        bg = c(0x000000); badge = c(0xF2F2F2); outline = c(0x000000); shadow = c(0x6E6E6E); text = c(0x000000)
        confetti = [c(0xD8D8D8), c(0xA8A8A8), c(0xBEBEBE), c(0xE6E6E6), c(0xA8A8A8)]
    }
    ctx.setFillColor(bg); ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

    // Confetti — the grade-reveal pieces, kept inside the icon's safe area.
    func piece(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ angle: CGFloat, _ color: CGColor, round: Bool = false) {
        ctx.saveGState()
        ctx.translateBy(x: x, y: y); ctx.rotate(by: angle * .pi / 180)
        let r = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
        ctx.addPath(round ? CGPath(ellipseIn: r, transform: nil)
                          : CGPath(roundedRect: r, cornerWidth: min(w, h) / 2.2, cornerHeight: min(w, h) / 2.2, transform: nil))
        ctx.setFillColor(color); ctx.fillPath()
        ctx.restoreGState()
    }
    piece(205, 215, 46, 92, 24, confetti[0])
    piece(812, 190, 50, 50, 0, confetti[1], round: true)
    piece(845, 760, 44, 88, -32, confetti[2])
    piece(178, 790, 40, 40, 0, confetti[3], round: true)
    piece(560, 128, 34, 34, 0, confetti[4], round: true)

    // The tilted grade badge with a hard offset shadow.
    let center = CGPoint(x: 500, y: 492), radius: CGFloat = 268, lineWidth: CGFloat = 26, offset: CGFloat = 26
    ctx.saveGState()
    ctx.translateBy(x: center.x, y: center.y); ctx.rotate(by: -6 * .pi / 180)
    let disc = CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)
    ctx.setFillColor(shadow); ctx.fillEllipse(in: disc.offsetBy(dx: offset, dy: offset))
    ctx.setFillColor(badge); ctx.fillEllipse(in: disc)
    ctx.setStrokeColor(outline); ctx.setLineWidth(lineWidth)
    ctx.strokeEllipse(in: disc.insetBy(dx: lineWidth / 2, dy: lineWidth / 2))

    // "AA" in SF Pro Rounded Heavy, like the app.
    let base = NSFont.systemFont(ofSize: 250, weight: .heavy)
    let font = NSFont(descriptor: base.fontDescriptor.withDesign(.rounded)!, size: 250)!
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor(cgColor: text)!, .kern: -10]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: "AA", attributes: attrs))
    let bounds = CTLineGetImageBounds(line, ctx)
    ctx.scaleBy(x: 1, y: -1)   // text draws upright
    ctx.textPosition = CGPoint(x: -bounds.midX, y: -bounds.midY)
    CTLineDraw(line, ctx)
    ctx.restoreGState()

    let image = ctx.makeImage()!
    let rep = NSBitmapImageRep(cgImage: image)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

let out = CommandLine.arguments[1]
render(.light, to: out + "/AppIcon-Light.png")
render(.dark, to: out + "/AppIcon-Dark.png")
render(.tinted, to: out + "/AppIcon-Tinted.png")
print("done")
