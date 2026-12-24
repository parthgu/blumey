import AppKit
import BlumeyShared
import GradientRenderer
import XCTest

@testable import BlumeySaver

@MainActor
final class SaverTests: XCTestCase {
    private func gradient(in view: NSView) -> GradientView? {
        view.subviews.lazy.compactMap { $0 as? GradientView }.first
    }

    func testSharedLookGoesThereAndBack() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)/look.json")
        addTeardownBlock { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        XCTAssertEqual(SharedLook.load(from: file), SharedLook(), "Daily when the app has never run")
        let look = SharedLook(
            customSeed: "caf\u{e9}", tuning: Tuning(speed: 2, grain: 3, tone: -0.5), clockOffset: -1.7e9, frameRate: 30)
        try look.save(to: file)
        XCTAssertEqual(SharedLook.load(from: file), look)
        try Data("nonsense".utf8).write(to: file)
        XCTAssertEqual(SharedLook.load(from: file), SharedLook())
        XCTAssertEqual(SharedLook().seed, DailySeed.string(for: .now))
    }

    func testStartsStopsAndLetsGo() throws {
        let saver = try XCTUnwrap(BlumeySaverView(frame: NSRect(x: 0, y: 0, width: 800, height: 500), isPreview: false))
        let window = NSWindow(
            contentRect: NSRect(x: -9000, y: -9000, width: 800, height: 500), styleMask: .borderless,
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = saver
        weak var first: GradientView?
        autoreleasepool {
            saver.startAnimation()
            first = gradient(in: saver)
            XCTAssertNotNil(first)
            XCTAssertEqual(saver.subviews.count, 2, "the picture and the seed")
            for _ in 0..<3 { saver.animateOneFrame() }
            saver.stopAnimation()
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        XCTAssertNil(first, "a forgotten screensaver must cost nothing")
        saver.animateOneFrame()

        saver.startAnimation()
        XCTAssertNotNil(gradient(in: saver), "and it can start again")
        saver.stopAnimation()
        window.close()
    }

    /// macOS starts a screensaver unseen when it is chosen, and never stops it.
    func testHoldsStillOnceSomebodyUsesTheMac() throws {
        let saver = try XCTUnwrap(BlumeySaverView(frame: NSRect(x: 0, y: 0, width: 800, height: 500), isPreview: false))
        var uptime = 1000.0, lastInput = 999.0, isRealOneUp = true
        saver.uptime = { uptime }
        saver.secondsSinceInput = { uptime - lastInput }
        saver.isRealOneUp = { isRealOneUp }
        func frame(at time: Double) {
            uptime = time
            saver.forgetLook()
            saver.animateOneFrame()
        }
        saver.startAnimation()
        lastInput = 1003
        frame(at: 1010)
        XCTAssertFalse(saver.isHeld, "a nudge of the mouse just after starting it by hand")
        lastInput = 1100
        frame(at: 1101)
        XCTAssertFalse(saver.isHeld, "a touch while the Mac is locked, with the real one still up")
        isRealOneUp = false
        saver.startAnimation()
        frame(at: 9000)
        XCTAssertFalse(saver.isHeld, "hours without a touch")
        lastInput = 9001
        frame(at: 9002)
        XCTAssertTrue(saver.isHeld)
        XCTAssertGreaterThan(saver.animationTimeInterval, 1)
        XCTAssertNotNil(gradient(in: saver), "the last picture stays")

        lastInput = 9100
        frame(at: 9500)
        XCTAssertTrue(saver.isHeld, "a pause in the typing doesn't bring it back")
        saver.startAnimation()
        XCTAssertFalse(saver.isHeld, "being started again does")
        XCTAssertLessThan(saver.animationTimeInterval, 1)
        frame(at: 9600)
        XCTAssertFalse(saver.isHeld)
        saver.stopAnimation()
    }

    func testSmallPreviewHasNoWords() throws {
        let saver = try XCTUnwrap(BlumeySaverView(frame: NSRect(x: 0, y: 0, width: 200, height: 120), isPreview: true))
        saver.startAnimation()
        XCTAssertEqual(saver.subviews.count, 1)
        saver.stopAnimation()
    }
}
