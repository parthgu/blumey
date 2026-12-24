import AppKit
import XCTest

@testable import BlumeyApp

final class MenuBarIconTests: XCTestCase {
    func testIsATintableRingHalfFullWithAWave() throws {
        let icon = NSImage.menuBarWave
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
        XCTAssertEqual(alpha(18, 4), 1, "the ring")
        XCTAssertEqual(alpha(18, 9), 0, "empty at the top")
        XCTAssertEqual(alpha(18, 28), 1, "full at the bottom")
        XCTAssertEqual(alpha(25, 16), 1, "the wave is high on the right")
        XCTAssertEqual(alpha(11, 16), 0, "and low on the left")
        XCTAssertEqual(alpha(1, 1), 0, "the corner")
    }
}
