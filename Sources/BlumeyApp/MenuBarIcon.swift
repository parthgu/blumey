import AppKit

extension NSImage {
    /// The bead of glass from the app icon in one colour: a disc with its
    /// reflection cut out. A template, so macOS tints it to suit the menu bar.
    static var menuBarBead: NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            NSBezierPath(ovalIn: NSRect(x: 1.5, y: 1.5, width: 15, height: 15)).fill()

            let (left, right) = (NSPoint(x: 4.25, y: 10.5), NSPoint(x: 13.75, y: 10.5))
            let reflection = NSBezierPath()
            reflection.move(to: left)
            reflection.curve(
                to: right, controlPoint1: NSPoint(x: 5.4, y: 16.2), controlPoint2: NSPoint(x: 12.6, y: 16.2))
            reflection.curve(
                to: left, controlPoint1: NSPoint(x: 11.9, y: 13.1), controlPoint2: NSPoint(x: 6.1, y: 13.1))
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            reflection.fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Blumey"
        return image
    }
}
