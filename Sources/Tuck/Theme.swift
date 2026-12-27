import AppKit
import SwiftUI

/// Denim and topstitch. The stitched outline is reserved for what is highlighted.
enum Theme {
    static let ground = color(light: 0xE9EEF7, dark: 0x1A2340)
    static let raised = color(light: 0xFFFFFF, dark: 0x26325A)
    static let text = color(light: 0x18213D, dark: 0xECF0FA)
    static let muted = color(light: 0x55628A, dark: 0x9DAACD)
    static let line = color(light: 0xC9D3E8, dark: 0x33406B)
    static let thread = color(light: 0xA87900, dark: 0xF3D56B)

    private static func color(light: Int, dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(
                srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1
            )
        })
    }
}

struct Stitch: ViewModifier {
    var radius: CGFloat
    var isOn: Bool

    func body(content: Content) -> some View {
        content.overlay {
            if isOn {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Theme.thread, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [5, 4.5]))
            }
        }
    }
}

enum PocketGlyph {
    /// A patch pocket: straight opening, rounded shoulders, shallow point at the bottom.
    static func path(in rect: CGRect) -> CGPath {
        let path = CGMutablePath()
        let corner = rect.width * 0.16
        let shoulder = CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.24)
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: shoulder.y), tangent2End: CGPoint(x: rect.midX, y: rect.minY), radius: corner)
        path.addArc(tangent1End: CGPoint(x: rect.midX, y: rect.minY), tangent2End: shoulder, radius: corner)
        path.addArc(tangent1End: shoulder, tangent2End: CGPoint(x: rect.minX, y: rect.maxY), radius: corner)
        path.closeSubpath()
        return path
    }

    static func menuBarImage() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.setLineWidth(1.5)
            context.setLineJoin(.round)
            context.setLineCap(.round)
            context.addPath(path(in: CGRect(x: 3, y: 2.25, width: 12, height: 13)))
            context.strokePath()
            context.setLineDash(phase: 0, lengths: [1.6, 2.6])
            context.move(to: CGPoint(x: 5.4, y: 11.6))
            context.addLine(to: CGPoint(x: 13, y: 11.6))
            context.strokePath()
            return true
        }
        image.isTemplate = true
        return image
    }
}
