import AppKit

/// The menu bar icon: a ring gauge drawn as a template image, so macOS tints it
/// for light and dark menu bars.
enum MenuIcon {
    static func gauge(percent: Int?, attention: Bool, side: CGFloat = 18,
                      color: NSColor = .black) -> NSImage {
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            let unit = rect.width / 18
            let center = NSPoint(x: rect.midX, y: rect.midY)
            let radius = 6.25 * unit, width = 2.5 * unit

            let track = NSBezierPath()
            track.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
            track.lineWidth = width
            color.withAlphaComponent(percent == nil ? 0.45 : 0.3).setStroke()
            if percent == nil { track.setLineDash([2.2 * unit, 2.2 * unit], count: 2, phase: 0) }
            track.stroke()

            if let percent, percent > 0 {
                let arc = NSBezierPath()
                let sweep = 360 * CGFloat(min(percent, 100)) / 100
                arc.appendArc(withCenter: center, radius: radius, startAngle: 90, endAngle: 90 - sweep, clockwise: true)
                arc.lineWidth = width
                arc.lineCapStyle = .round
                color.setStroke()
                arc.stroke()
            }
            if attention {
                color.setFill()
                let r = 1.9 * unit
                NSBezierPath(ovalIn: NSRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)).fill()
            }
            return true
        }
        image.isTemplate = color == .black
        return image
    }

    /// Writes the gauge, enlarged and in white, to a PNG: for checking the drawing.
    static func write(percent: Int?, attention: Bool, to path: String) -> Bool {
        let side: CGFloat = 144
        let icon = gauge(percent: percent, attention: attention, side: side, color: .white)
        let out = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSColor(white: 0.12, alpha: 1).setFill(); rect.fill()
            icon.draw(in: rect)
            return true
        }
        guard let tiff = out.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return false }
        return (try? png.write(to: URL(fileURLWithPath: path))) != nil
    }
}
