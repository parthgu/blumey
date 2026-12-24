import AppKit

extension NSImage {
    /// A ring, half full, with one strong wave. A template, so macOS tints it to
    /// suit the menu bar. The website draws the same shape in its own menu bar.
    static var menuBarWave: NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            // Drawn around the middle, with y pointing down, and 15 points across.
            let transform = NSAffineTransform()
            transform.translateX(by: 9, yBy: 9)
            transform.scale(by: 15 / 14.2)
            transform.concat()
            NSColor.black.set()

            let ring = NSBezierPath(ovalIn: NSRect(x: -6.4, y: -6.4, width: 12.8, height: 12.8))
            ring.lineWidth = 1.4
            ring.stroke()

            let water = NSBezierPath()
            water.move(to: NSPoint(x: 6.08, y: -2))
            water.curve(
                to: NSPoint(x: 0.5, y: -0.2),
                controlPoint1: NSPoint(x: 4.2, y: -4.6), controlPoint2: NSPoint(x: 2.2, y: -3.4))
            water.curve(
                to: NSPoint(x: -6.32, y: -1),
                controlPoint1: NSPoint(x: -1.2, y: 3), controlPoint2: NSPoint(x: -3.2, y: 4))
            // Round the bottom of the ring, back to where the wave started.
            water.appendArc(withCenter: .zero, radius: 6.4, startAngle: 189, endAngle: -18.2, clockwise: true)
            water.close()
            water.fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Blumey"
        return image
    }
}
