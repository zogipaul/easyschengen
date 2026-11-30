// Usage: compose <screenshot.png> <out.png> <headline> <subline> <variant: red|night|green>
// Builds a 1320x2868 (6.9") App Store image: festive background, caption and device frame.
import AppKit
import CoreGraphics

let a = CommandLine.arguments
let shot = NSImage(contentsOfFile: a[1])!
var r = CGRect(x: 0, y: 0, width: 1320, height: 2868)
let shotCG = shot.cgImage(forProposedRect: &r, context: nil, hints: nil)!
let headline = a[3].replacingOccurrences(of: "\\n", with: "\n")
let subline = a[4]
let variant = a[5]

let W: CGFloat = 1320, H: CGFloat = 2868
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.translateBy(x: 0, y: H); ctx.scaleBy(x: 1, y: -1) // top-left origin
func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ al: CGFloat = 1) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: al) }

// Background
let colors: [CGColor]
switch variant {
case "night": colors = [c(0.05, 0.09, 0.22), c(0.02, 0.04, 0.12)]
case "green": colors = [c(0.07, 0.42, 0.27), c(0.02, 0.18, 0.12)]
default: colors = [c(0.80, 0.11, 0.19), c(0.42, 0.03, 0.10)]
}
let bg = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: 0), end: CGPoint(x: W * 0.6, y: H), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
// soft glow behind the phone
let glow = CGGradient(colorsSpace: cs, colors: [c(1, 0.85, 0.5, 0.22), c(1, 0.85, 0.5, 0)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: W/2, y: 1500), startRadius: 0, endCenter: CGPoint(x: W/2, y: 1500), endRadius: 900, options: [])

// Snowfall
var seed: UInt64 = 7
func rnd() -> CGFloat { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return CGFloat(Double(seed >> 11) / Double(1 << 53)) }
for _ in 0..<150 {
    let x = rnd() * W, y = rnd() * H, rad = 3 + rnd() * 9
    if y > 180 && y < 600 && x > 60 && x < W - 60 { continue } // keep the caption clean
    ctx.setFillColor(c(1, 1, 1, 0.18 + rnd() * 0.5))
    ctx.fillEllipse(in: CGRect(x: x - rad, y: y - rad, width: 2 * rad, height: 2 * rad))
}
// A few gold sparkles
func sparkle(_ p: CGPoint, _ s: CGFloat) {
    let path = CGMutablePath()
    path.move(to: CGPoint(x: p.x, y: p.y - s))
    path.addQuadCurve(to: CGPoint(x: p.x + s, y: p.y), control: p)
    path.addQuadCurve(to: CGPoint(x: p.x, y: p.y + s), control: p)
    path.addQuadCurve(to: CGPoint(x: p.x - s, y: p.y), control: p)
    path.addQuadCurve(to: CGPoint(x: p.x, y: p.y - s), control: p)
    ctx.addPath(path); ctx.setFillColor(c(1, 0.84, 0.35, 0.95)); ctx.fillPath()
}
sparkle(CGPoint(x: 140, y: 150), 34); sparkle(CGPoint(x: 1190, y: 120), 26); sparkle(CGPoint(x: 1215, y: 640), 22); sparkle(CGPoint(x: 95, y: 700), 18)

// Text (draw via AppKit in flipped context)
let ns = NSGraphicsContext(cgContext: ctx, flipped: true)
NSGraphicsContext.current = ns
let para = NSMutableParagraphStyle(); para.alignment = .center; para.lineSpacing = 4
let h = NSAttributedString(string: headline, attributes: [
    .font: NSFont.systemFont(ofSize: 112, weight: .heavy),
    .foregroundColor: NSColor.white, .paragraphStyle: para, .kern: -1.5])
let hRect = h.boundingRect(with: CGSize(width: W - 140, height: 600), options: [.usesLineFragmentOrigin])
h.draw(with: CGRect(x: 70, y: 200, width: W - 140, height: hRect.height), options: [.usesLineFragmentOrigin])
let s = NSAttributedString(string: subline, attributes: [
    .font: NSFont.systemFont(ofSize: 50, weight: .medium),
    .foregroundColor: NSColor(calibratedRed: 1, green: 0.88, blue: 0.62, alpha: 1), .paragraphStyle: para])
s.draw(with: CGRect(x: 90, y: 200 + hRect.height + 36, width: W - 180, height: 200), options: [.usesLineFragmentOrigin])
NSGraphicsContext.current = nil

// Phone
let scale: CGFloat = 0.74
let sw = W * scale, sh = H * scale
let px = (W - sw) / 2, py: CGFloat = 200 + hRect.height + 170
let bezel: CGFloat = 26
let outer = CGRect(x: px - bezel, y: py - bezel, width: sw + 2 * bezel, height: sh + 2 * bezel)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 40), blur: 90, color: c(0, 0, 0, 0.5))
ctx.addPath(CGPath(roundedRect: outer, cornerWidth: 150, cornerHeight: 150, transform: nil))
ctx.setFillColor(c(0.08, 0.08, 0.10)); ctx.fillPath()
ctx.restoreGState()
// frame rim highlight
ctx.addPath(CGPath(roundedRect: outer.insetBy(dx: 3, dy: 3), cornerWidth: 147, cornerHeight: 147, transform: nil))
ctx.setStrokeColor(c(0.45, 0.45, 0.5, 0.8)); ctx.setLineWidth(5); ctx.strokePath()
let screen = CGRect(x: px, y: py, width: sw, height: sh)
ctx.saveGState()
ctx.addPath(CGPath(roundedRect: screen, cornerWidth: 124, cornerHeight: 124, transform: nil))
ctx.clip()
// draw screenshot upright inside flipped context
ctx.translateBy(x: screen.minX, y: screen.maxY); ctx.scaleBy(x: 1, y: -1)
ctx.interpolationQuality = .high
ctx.draw(shotCG, in: CGRect(x: 0, y: 0, width: sw, height: sh))
ctx.restoreGState()
// Dynamic Island (simctl screenshots omit it)
let island = CGRect(x: px + 517 * scale, y: py + 43 * scale, width: 288 * scale, height: 107 * scale)
ctx.addPath(CGPath(roundedRect: island, cornerWidth: island.height / 2, cornerHeight: island.height / 2, transform: nil))
ctx.setFillColor(c(0, 0, 0)); ctx.fillPath()

let out = ctx.makeImage()!
try! NSBitmapImageRep(cgImage: out).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[2]))
