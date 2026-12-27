// Draws the app icon: a note tucked into a denim patch pocket.
// Usage: swift scripts/icon.swift <output.iconset>
import AppKit

let out = URL(filePath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

func color(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

func pocket(_ r: CGRect) -> CGPath {
    let p = CGMutablePath(), c = r.width * 0.12, y = r.minY + r.height * 0.22
    p.move(to: CGPoint(x: r.minX, y: r.maxY))
    p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
    p.addArc(tangent1End: CGPoint(x: r.maxX, y: y), tangent2End: CGPoint(x: r.midX, y: r.minY), radius: c)
    p.addArc(tangent1End: CGPoint(x: r.midX, y: r.minY), tangent2End: CGPoint(x: r.minX, y: y), radius: c)
    p.addArc(tangent1End: CGPoint(x: r.minX, y: y), tangent2End: CGPoint(x: r.minX, y: r.maxY), radius: c)
    p.closeSubpath()
    return p
}

func draw(_ g: CGContext) { // 1024 pt canvas
    let thread = color(0xF3D56B).cgColor
    g.addPath(CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 186, cornerHeight: 186, transform: nil))
    g.setFillColor(color(0x1A2340).cgColor)
    g.fillPath()

    // The note, drawn first so the pocket covers its lower half
    g.saveGState()
    g.translateBy(x: 512, y: 560)
    g.rotate(by: -0.1)
    g.addPath(CGPath(roundedRect: CGRect(x: -150, y: -200, width: 300, height: 470), cornerWidth: 30, cornerHeight: 30, transform: nil))
    g.setFillColor(color(0xECF0FA).cgColor)
    g.fillPath()
    g.setFillColor(color(0x9DAACD).cgColor)
    for (y, width) in [(196.0, 190.0), (138.0, 130.0)] {
        g.addPath(CGPath(roundedRect: CGRect(x: -100, y: y, width: width, height: 24), cornerWidth: 12, cornerHeight: 12, transform: nil))
    }
    g.fillPath()
    g.restoreGState()

    g.addPath(pocket(CGRect(x: 252, y: 176, width: 520, height: 500)))
    g.setFillColor(color(0x4A62A8).cgColor)
    g.fillPath()

    g.setStrokeColor(thread)
    g.setLineCap(.round)
    g.setLineWidth(13)
    g.setLineDash(phase: 0, lengths: [30, 27])
    g.addPath(pocket(CGRect(x: 282, y: 212, width: 460, height: 434)))
    g.strokePath()
    g.move(to: CGPoint(x: 290, y: 566))
    g.addLine(to: CGPoint(x: 734, y: 566))
    g.strokePath()
}

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = points * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let context = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.current = context
        context.cgContext.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)
        draw(context.cgContext)
        context.flushGraphics()
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try rep.representation(using: .png, properties: [:])!.write(to: out.appending(path: name))
    }
}
