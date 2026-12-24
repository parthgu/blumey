import AppKit
import XCTest

@testable import BlumeyApp

final class MenuBarIconTests: XCTestCase {
    func testIsTheAppIconInOneColour() throws {
        let icon = NSImage.menuBarIcon
        XCTAssertTrue(icon.isTemplate)
        XCTAssertEqual(icon.size, NSSize(width: 18, height: 18))
        XCTAssertEqual(icon.accessibilityDescription, "Blumey")

        let bitmap = try XCTUnwrap(
            NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: 36, pixelsHigh: 36, bitsPerSample: 8, samplesPerPixel: 4,
                hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        icon.draw(in: NSRect(x: 0, y: 0, width: 36, height: 36))
        // Rows count from the top.
        func alpha(_ x: Int, _ y: Int) -> Double { Double(bitmap.colorAt(x: x, y: y)?.alphaComponent ?? -1) }
        XCTAssertEqual(alpha(4, 18), 0.35, accuracy: 0.02, "the plate")
        XCTAssertEqual(alpha(17, 8), 1, "the bead, above the ribbon")
        XCTAssertEqual(alpha(23, 23), 1, "and below it")
        XCTAssertEqual(alpha(10, 18), 0.7, accuracy: 0.02, "its lighter corner")
        XCTAssertEqual(alpha(19, 14), 0, "the ribbon")
        XCTAssertEqual(alpha(11, 25), 0, "on its way down")
        XCTAssertEqual(alpha(1, 1), 0, "outside")
    }
}
