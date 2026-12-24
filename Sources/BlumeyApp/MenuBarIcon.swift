import AppKit

extension NSImage {
    /// The app icon without its colours: the plate, the bead and the ribbon that
    /// flows through it, traced from `Design/icon.png`. A template, so macOS tints
    /// it to suit the menu bar. The website draws the same shape in its menu bars.
    static var menuBarIcon: NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            let plate = NSBezierPath(roundedRect: NSRect(x: 1, y: 1, width: 16, height: 16), xRadius: 4, yRadius: 4)
            plate.appendOval(in: NSRect(x: 3, y: 3, width: 12, height: 12))
            plate.windingRule = .evenOdd
            NSColor.black.withAlphaComponent(0.35).setFill()
            plate.fill()

            // The bead is a circle of radius 1 around the middle, with y pointing
            // down. The ribbon is what the three parts leave open.
            let transform = NSAffineTransform()
            transform.translateX(by: 9, yBy: 9)
            transform.scale(by: 6)
            transform.concat()

            NSColor.black.setFill()
            let above = NSBezierPath()
            above.move(to: NSPoint(x: -0.9, y: -0.436))
            above.curve(
                to: NSPoint(x: 0.13, y: -0.65),
                controlPoint1: NSPoint(x: -0.55, y: -0.44), controlPoint2: NSPoint(x: -0.2, y: -0.58))
            above.curve(
                to: NSPoint(x: 0.67, y: -0.742),
                controlPoint1: NSPoint(x: 0.46, y: -0.72), controlPoint2: NSPoint(x: 0.5, y: -0.74))
            above.appendArc(withCenter: .zero, radius: 1, startAngle: -47.9, endAngle: -154.2, clockwise: true)
            above.fill()

            let below = NSBezierPath()
            below.move(to: NSPoint(x: 0.83, y: -0.558))
            below.curve(
                to: NSPoint(x: 0, y: 0.15),
                controlPoint1: NSPoint(x: 0.6, y: -0.25), controlPoint2: NSPoint(x: 0.3, y: -0.08))
            below.curve(
                to: NSPoint(x: -0.46, y: 0.888),
                controlPoint1: NSPoint(x: -0.3, y: 0.38), controlPoint2: NSPoint(x: -0.47, y: 0.6))
            below.appendArc(withCenter: .zero, radius: 1, startAngle: 117.4, endAngle: -33.9, clockwise: true)
            below.fill()

            // The warm corner, a shade lighter than the rest.
            NSColor.black.withAlphaComponent(0.7).setFill()
            let corner = NSBezierPath()
            corner.move(to: NSPoint(x: -0.975, y: -0.222))
            corner.curve(
                to: NSPoint(x: -0.35, y: -0.3),
                controlPoint1: NSPoint(x: -0.75, y: -0.3), controlPoint2: NSPoint(x: -0.5, y: -0.32))
            corner.curve(
                to: NSPoint(x: -0.47, y: 0),
                controlPoint1: NSPoint(x: -0.24, y: -0.28), controlPoint2: NSPoint(x: -0.35, y: -0.15))
            corner.curve(
                to: NSPoint(x: -0.877, y: 0.48),
                controlPoint1: NSPoint(x: -0.59, y: 0.15), controlPoint2: NSPoint(x: -0.72, y: 0.3))
            corner.appendArc(withCenter: .zero, radius: 1, startAngle: 151.3, endAngle: 192.8)
            corner.fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Blumey"
        return image
    }
}
