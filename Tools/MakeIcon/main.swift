// Draws the app icon.
// usage: swift run MakeIcon App/Assets.xcassets/AppIcon.appiconset/AppIcon.png
import AppKit
import CoreGraphics
import ImageIO

let args = CommandLine.arguments
guard args.count > 1 else { print("usage: MakeIcon <out.png>"); exit(2) }

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}
let space = CGColorSpace(name: CGColorSpace.sRGB)!
func gradient(_ colors: [CGColor]) -> CGGradient { CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)! }

guard let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { exit(2) }

// Felt, darker towards the corners. iOS rounds the corners itself, so the tile fills the image.
ctx.drawRadialGradient(gradient([rgb(0x2C8263), rgb(0x123D2D)]), startCenter: CGPoint(x: 512, y: 600), startRadius: 0, endCenter: CGPoint(x: 512, y: 512), endRadius: 760, options: [.drawsAfterEndLocation])

// A length of pegboard running corner to corner.
ctx.saveGState()
ctx.translateBy(x: 512, y: 512)
ctx.rotate(by: .pi / 5)
let board = CGRect(x: -900, y: -215, width: 1800, height: 430)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 40, color: rgb(0, 0.6))
ctx.setFillColor(rgb(0x7A4A2B)); ctx.fill(board)
ctx.restoreGState()
ctx.saveGState()
ctx.clip(to: board)
ctx.drawLinearGradient(gradient([rgb(0xD2A368), rgb(0x8A5630)]), start: CGPoint(x: 0, y: 215), end: CGPoint(x: 0, y: -215), options: [])
// Grain.
var seed: UInt32 = 11
for _ in 0..<60 {
    seed = seed &* 1_664_525 &+ 1_013_904_223
    let y = CGFloat(seed >> 8 & 0xFFFF) / 65_535 * 430 - 215
    seed = seed &* 1_664_525 &+ 1_013_904_223
    let x = CGFloat(seed >> 8 & 0xFFFF) / 65_535 * 1800 - 900
    ctx.move(to: CGPoint(x: x, y: y))
    ctx.addCurve(to: CGPoint(x: x + 520, y: y + 6), control1: CGPoint(x: x + 160, y: y - 8), control2: CGPoint(x: x + 360, y: y + 10))
    ctx.setStrokeColor(rgb(0, 0.07)); ctx.setLineWidth(4); ctx.strokePath()
}
ctx.restoreGState()
ctx.setStrokeColor(rgb(0xFFFFFF, 0.22)); ctx.setLineWidth(5)
ctx.stroke(CGRect(x: -900, y: -212, width: 1800, height: 424))

// Two lanes of holes.
let pitch: CGFloat = 150
func hole(_ column: Int, _ lane: Int) -> CGPoint { CGPoint(x: (CGFloat(column) - 2.5) * pitch, y: lane == 0 ? 92 : -92) }
for lane in 0..<2 {
    for column in -2..<8 {
        let c = hole(column, lane)
        ctx.setFillColor(rgb(0x1E0F06, 0.85))
        ctx.fillEllipse(in: CGRect(x: c.x - 27, y: c.y - 27, width: 54, height: 54))
        ctx.setStrokeColor(rgb(0xFFFFFF, 0.18)); ctx.setLineWidth(3)
        ctx.addArc(center: c, radius: 28, startAngle: .pi * 1.1, endAngle: .pi * 1.9, clockwise: false)
        ctx.strokePath()
    }
}

/// A peg seen from above.
func peg(_ center: CGPoint, _ colors: [CGColor]) {
    let radius: CGFloat = 62
    let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 10, height: -14), blur: 22, color: rgb(0, 0.6))
    ctx.setFillColor(colors[1]); ctx.fillEllipse(in: rect)
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addEllipse(in: rect); ctx.clip()
    ctx.drawRadialGradient(gradient(colors), startCenter: CGPoint(x: center.x - radius * 0.3, y: center.y + radius * 0.35), startRadius: 0, endCenter: center, endRadius: radius * 1.2, options: [.drawsAfterEndLocation])
    ctx.restoreGState()
    ctx.setStrokeColor(rgb(0xFFFFFF, 0.3)); ctx.setLineWidth(4)
    ctx.strokeEllipse(in: rect.insetBy(dx: 20, dy: 20))
}
peg(hole(1, 0), [rgb(0xFF8A7B), rgb(0xA81F17)])
peg(hole(3, 0), [rgb(0xFF8A7B), rgb(0xA81F17)])
peg(hole(2, 1), [rgb(0x8CC4FF), rgb(0x1A52A8)])
peg(hole(4, 1), [rgb(0x8CC4FF), rgb(0x1A52A8)])
ctx.restoreGState()

guard let image = ctx.makeImage(),
      let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: args[1]) as CFURL, "public.png" as CFString, 1, nil) else { exit(2) }
CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else { exit(2) }
