import AppKit
import XCTest

@testable import BlumeyApp

@MainActor
final class ModelTests: XCTestCase {
    private func makeDefaults() -> UserDefaults {
        let name = "blumey-tests-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: name) }
        return UserDefaults(suiteName: name)!
    }

    // MARK: Pausing

    func testKeepsMovingWhenNothingIsWrong() {
        XCTAssertNil(PauseReason.current(SystemConditions(), pausedByUser: false, pausesOnBattery: true))
    }

    func testEachConditionPauses() {
        func reason(_ change: (inout SystemConditions) -> Void) -> PauseReason? {
            var conditions = SystemConditions()
            change(&conditions)
            return .current(conditions, pausedByUser: false, pausesOnBattery: true)
        }
        XCTAssertEqual(reason { $0.isLocked = true }, .locked)
        XCTAssertEqual(reason { $0.isAsleep = true }, .asleep)
        XCTAssertEqual(reason { $0.isLowPowerMode = true }, .lowPowerMode)
        XCTAssertEqual(reason { $0.isOnBattery = true }, .battery)
    }

    func testBatterySettingOnlyAffectsBattery() {
        var conditions = SystemConditions()
        conditions.isOnBattery = true
        XCTAssertNil(PauseReason.current(conditions, pausedByUser: false, pausesOnBattery: false))
        conditions.isLowPowerMode = true
        XCTAssertEqual(
            PauseReason.current(conditions, pausedByUser: false, pausesOnBattery: false), .lowPowerMode)
    }

    // MARK: Seeds and saved choices

    func testDailySeedUsesTheLocalDate() {
        let date = Date(timeIntervalSince1970: 1_798_000_000)  // 2026-12-23 04:26 UTC
        XCTAssertEqual(DailySeed.string(for: date, timeZone: TimeZone(identifier: "UTC")!), "2026-12-23")
        XCTAssertEqual(
            DailySeed.string(for: date, timeZone: TimeZone(identifier: "America/Los_Angeles")!), "2026-12-22")
    }

    func testStartsDailyAndPausesOnBattery() {
        let model = AppModel(defaults: makeDefaults())
        XCTAssertNil(model.customSeed)
        XCTAssertEqual(model.seed, DailySeed.string(for: .now))
        XCTAssertTrue(model.pausesOnBattery)
    }

    func testChoicesSurviveARelaunch() {
        let defaults = makeDefaults()
        let model = AppModel(defaults: defaults)
        model.customSeed = "blumey"
        model.tuning.speed = 1.5
        model.pausesOnBattery = false

        let next = AppModel(defaults: defaults)
        XCTAssertEqual(next.seed, "blumey")
        XCTAssertEqual(next.tuning.speed, 1.5)
        XCTAssertFalse(next.pausesOnBattery)

        next.customSeed = nil
        XCTAssertNil(AppModel(defaults: defaults).customSeed)
    }

    func testChangingSpeedDoesNotMoveThePicture() {
        let defaults = makeDefaults()
        let model = AppModel(defaults: defaults)
        func position(at now: Double) -> Double { now * model.tuning.speed + model.clockOffset }
        let now = Date().timeIntervalSince1970
        model.tuning.speed = 3
        XCTAssertEqual(position(at: now), now, accuracy: 0.5)
        model.tuning.speed = 0
        XCTAssertEqual(position(at: now), now, accuracy: 0.5)
        model.resetTuning()
        XCTAssertEqual(position(at: now), now)

        // After a relaunch, the picture depends only on the clock and settings.
        model.tuning.speed = 2
        XCTAssertEqual(AppModel(defaults: defaults).clockOffset, 0)
    }

    // MARK: System wallpaper, with macOS replaced by a stand-in

    private final class FakeDesktop {
        var url: URL? = URL(filePath: "/Users/someone/holiday.jpg")
    }

    func testStillRemembersAndRestoresTheOldWallpaper() throws {
        let screen = try XCTUnwrap(NSScreen.screens.first, "needs a display")
        let id = try XCTUnwrap(screen.displayID)
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let desktop = FakeDesktop()
        let still = StillWallpaper(
            folder: folder, defaults: makeDefaults(),
            system: .init(current: { _ in desktop.url }, set: { url, _ in desktop.url = url }, screens: { [screen] }))
        let image = try XCTUnwrap(
            CGContext(
                data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            )?.makeImage())

        try still.use(image, on: screen, displayID: id)
        let first = desktop.url
        try still.use(image, on: screen, displayID: id)
        XCTAssertNotEqual(first, desktop.url, "macOS ignores a changed file with the same name")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).count, 1)
        XCTAssertTrue(still.isInUse)

        try still.restore()
        XCTAssertEqual(desktop.url?.path, "/Users/someone/holiday.jpg")
        XCTAssertFalse(still.isInUse)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).count, 0)
    }

    func testRestoreLeavesANewerChoiceAlone() throws {
        let screen = try XCTUnwrap(NSScreen.screens.first, "needs a display")
        let id = try XCTUnwrap(screen.displayID)
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let desktop = FakeDesktop()
        let still = StillWallpaper(
            folder: folder, defaults: makeDefaults(),
            system: .init(current: { _ in desktop.url }, set: { url, _ in desktop.url = url }, screens: { [screen] }))
        let image = try XCTUnwrap(
            CGContext(
                data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            )?.makeImage())
        try still.use(image, on: screen, displayID: id)
        desktop.url = URL(filePath: "/Users/someone/newer.jpg")
        try still.restore()
        XCTAssertEqual(desktop.url?.path, "/Users/someone/newer.jpg")
        XCTAssertFalse(still.isInUse)
    }

    // MARK: Windows

    func testWallpaperSitsBetweenTheSystemWallpaperAndTheIcons() {
        let level = WallpaperWindow.desktopLevel.rawValue
        XCTAssertGreaterThan(level, Int(CGWindowLevelForKey(.desktopWindow)))
        XCTAssertLessThan(level, Int(CGWindowLevelForKey(.desktopIconWindow)))
    }
}
