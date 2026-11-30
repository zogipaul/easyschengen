import AppKit
import CoreGraphics

let args = CommandLine.arguments
let src = NSImage(contentsOfFile: args[1])!
var rect = CGRect(x: 0, y: 0, width: 1024, height: 1024)
let base = src.cgImage(forProposedRect: &rect, context: nil, hints: nil)!
let S: CGFloat = 1024
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.draw(base, in: CGRect(x: 0, y: 0, width: S, height: S))
// work in top-left coordinates
ctx.translateBy(x: 0, y: S); ctx.scaleBy(x: 1, y: -1)

func c(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
let white = c(1, 1, 1)

// Night-sky vignette for a wintery mood
let grad = CGGradient(colorsSpace: cs, colors: [c(0.02,0.05,0.25,0), c(0.02,0.04,0.20,0.35)] as CFArray, locations: [0.4, 1])!
ctx.drawRadialGradient(grad, startCenter: CGPoint(x: 512, y: 480), startRadius: 0, endCenter: CGPoint(x: 512, y: 480), endRadius: 760, options: [.drawsAfterEndLocation])

// Background snowflakes (deterministic)
var seed: UInt64 = 42
func rnd() -> CGFloat { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return CGFloat(Double(seed >> 11) / Double(1 << 53)) }
for _ in 0..<70 {
    let x = rnd() * S, y = rnd() * S, r = 3 + rnd() * 7
    // keep clear of the calendar
    if x > 270 && x < 760 && y > 250 && y < 770 { continue }
    ctx.setFillColor(c(1, 1, 1, 0.35 + rnd() * 0.5))
    ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2*r, height: 2*r))
}

// Christmas Eve: turn one grid cell red with a gold star  (row 3, col 4 -> x 610-680, y 625-692)
let cell = CGRect(x: 610, y: 625, width: 70, height: 67)
ctx.setFillColor(white); ctx.fill(cell.insetBy(dx: -2, dy: -2))
ctx.addPath(CGPath(roundedRect: cell, cornerWidth: 12, cornerHeight: 12, transform: nil))
ctx.setFillColor(c(0.82, 0.10, 0.17)); ctx.fillPath()
func star(_ center: CGPoint, _ R: CGFloat, _ color: CGColor) {
    let p = CGMutablePath()
    for i in 0..<10 {
        let rad = i % 2 == 0 ? R : R * 0.42
        let a = -CGFloat.pi / 2 + CGFloat(i) * .pi / 5
        let pt = CGPoint(x: center.x + cos(a) * rad, y: center.y + sin(a) * rad)
        i == 0 ? p.move(to: pt) : p.addLine(to: pt)
    }
    p.closeSubpath(); ctx.addPath(p); ctx.setFillColor(color); ctx.fillPath()
}
star(CGPoint(x: 645, y: 660), 24, c(1, 0.84, 0.2))

// Hide the ring punch-outs under the snow
ctx.setFillColor(white); ctx.fill(CGRect(x: 300, y: 330, width: 425, height: 90))

// Snow cap along the calendar's top edge
ctx.saveGState()
let cap = CGMutablePath()
cap.move(to: CGPoint(x: 284, y: 372))
cap.addCurve(to: CGPoint(x: 300, y: 318), control1: CGPoint(x: 280, y: 345), control2: CGPoint(x: 286, y: 326))
cap.addLine(to: CGPoint(x: 726, y: 318))
cap.addCurve(to: CGPoint(x: 742, y: 380), control1: CGPoint(x: 742, y: 330), control2: CGPoint(x: 748, y: 360))
// drippy lower edge
cap.addCurve(to: CGPoint(x: 680, y: 392), control1: CGPoint(x: 730, y: 402), control2: CGPoint(x: 700, y: 404))
cap.addCurve(to: CGPoint(x: 560, y: 388), control1: CGPoint(x: 640, y: 380), control2: CGPoint(x: 600, y: 410))
cap.addCurve(to: CGPoint(x: 440, y: 392), control1: CGPoint(x: 520, y: 370), control2: CGPoint(x: 480, y: 412))
cap.addCurve(to: CGPoint(x: 284, y: 372), control1: CGPoint(x: 380, y: 372), control2: CGPoint(x: 330, y: 400))
cap.closeSubpath()
ctx.setShadow(offset: CGSize(width: 0, height: 4), blur: 10, color: c(0.1, 0.2, 0.5, 0.35))
ctx.addPath(cap); ctx.setFillColor(c(0.97, 0.98, 1)); ctx.fillPath()
ctx.restoreGState()
// subtle top bulge so the snow reads as a pile
ctx.addPath(CGPath(ellipseIn: CGRect(x: 300, y: 296, width: 430, height: 52), transform: nil))
ctx.setFillColor(c(0.97, 0.98, 1)); ctx.fillPath()
// redraw rings over the snow (left ring)
func ring(_ x: CGFloat) {
    ctx.addPath(CGPath(roundedRect: CGRect(x: x - 27, y: 272, width: 54, height: 112), cornerWidth: 27, cornerHeight: 27, transform: nil))
    ctx.setFillColor(c(0.05, 0.22, 0.65)); ctx.fillPath()
    ctx.addPath(CGPath(roundedRect: CGRect(x: x - 20, y: 274, width: 40, height: 104), cornerWidth: 20, cornerHeight: 20, transform: nil))
    ctx.setFillColor(white); ctx.fillPath()
}
ring(410)

// Santa hat sitting on the top-right corner
ctx.saveGState()
ctx.translateBy(x: 640, y: 318)
ctx.rotate(by: 0.30)
ctx.setShadow(offset: CGSize(width: 0, height: 10), blur: 18, color: c(0.05, 0.05, 0.25, 0.45))
let hat = CGMutablePath()
hat.move(to: CGPoint(x: -120, y: 0))
hat.addCurve(to: CGPoint(x: 30, y: -190), control1: CGPoint(x: -110, y: -110), control2: CGPoint(x: -40, y: -190))
hat.addCurve(to: CGPoint(x: 165, y: -80), control1: CGPoint(x: 100, y: -190), control2: CGPoint(x: 150, y: -140))
hat.addCurve(to: CGPoint(x: 120, y: 0), control1: CGPoint(x: 140, y: -60), control2: CGPoint(x: 125, y: -30))
hat.closeSubpath()
ctx.addPath(hat)
ctx.clip()
let hatGrad = CGGradient(colorsSpace: cs, colors: [c(0.93, 0.17, 0.20), c(0.62, 0.04, 0.10)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(hatGrad, start: CGPoint(x: -100, y: -180), end: CGPoint(x: 120, y: 0), options: [])
ctx.resetClip()
ctx.restoreGState()

ctx.saveGState()
ctx.translateBy(x: 640, y: 318)
ctx.rotate(by: 0.30)
ctx.setShadow(offset: CGSize(width: 0, height: 6), blur: 12, color: c(0.05, 0.05, 0.25, 0.35))
// fur band
ctx.addPath(CGPath(roundedRect: CGRect(x: -142, y: -28, width: 284, height: 64), cornerWidth: 32, cornerHeight: 32, transform: nil))
ctx.setFillColor(c(0.98, 0.98, 1)); ctx.fillPath()
// pompom
ctx.fillEllipse(in: CGRect(x: 128, y: -110, width: 76, height: 76))
ctx.restoreGState()

// Snow drift along the bottom
let drift = CGMutablePath()
drift.move(to: CGPoint(x: 0, y: 940))
drift.addCurve(to: CGPoint(x: 400, y: 935), control1: CGPoint(x: 130, y: 900), control2: CGPoint(x: 280, y: 900))
drift.addCurve(to: CGPoint(x: 1024, y: 925), control1: CGPoint(x: 560, y: 975), control2: CGPoint(x: 820, y: 880))
drift.addLine(to: CGPoint(x: 1024, y: 1024)); drift.addLine(to: CGPoint(x: 0, y: 1024)); drift.closeSubpath()
ctx.addPath(drift); ctx.setFillColor(c(0.95, 0.97, 1)); ctx.fillPath()

let out = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: out)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2]))
