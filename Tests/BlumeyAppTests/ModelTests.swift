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
        XCTAssertFalse(model.showsOnLockScreen)
    }

    func testChoicesSurviveARelaunch() {
        let defaults = makeDefaults()
        let model = AppModel(defaults: defaults)
        model.customSeed = "blumey"
        model.tuning.speed = 1.5
        model.pausesOnBattery = false
        model.showsOnLockScreen = true

        let next = AppModel(defaults: defaults)
        XCTAssertEqual(next.seed, "blumey")
        XCTAssertEqual(next.tuning.speed, 1.5)
        XCTAssertFalse(next.pausesOnBattery)
        XCTAssertTrue(next.showsOnLockScreen)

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

    /// Stands in for macOS: remembers one wallpaper, and refuses missing files.
    private final class FakeDesktop {
        let screen: NSScreen
        let id: CGDirectDisplayID
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let original: URL
        var url: URL?

        init() throws {
            screen = try XCTUnwrap(NSScreen.screens.first, "needs a display")
            id = try XCTUnwrap(screen.displayID)
            original = folder.appending(path: "holiday.jpg")
            url = original
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data("holiday".utf8).write(to: original)
        }

        @MainActor func still(_ defaults: UserDefaults) -> StillWallpaper {
            StillWallpaper(
                folder: folder.appending(path: "Blumey"), defaults: defaults,
                system: .init(
                    current: { _ in self.url },
                    set: { url, _ in
                        guard FileManager.default.fileExists(atPath: url.path) else {
                            throw CocoaError(.fileNoSuchFile)
                        }
                        self.url = url
                    },
                    screens: { [self.screen] }))
        }

        func files(in name: String) -> [String] {
            (try? FileManager.default.contentsOfDirectory(atPath: folder.appending(path: "Blumey/\(name)").path)) ?? []
        }
    }

    private func makeDesktop() throws -> FakeDesktop {
        let desktop = try FakeDesktop()
        addTeardownBlock { [folder = desktop.folder] in try? FileManager.default.removeItem(at: folder) }
        return desktop
    }

    private func use(_ still: StillWallpaper, on desktop: FakeDesktop) async throws {
        let image = try XCTUnwrap(
            CGContext(
                data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            )?.makeImage())
        let file = try await still.write(image, displayID: desktop.id)
        try still.use(file, on: desktop.screen, displayID: desktop.id)
    }

    func testStillRemembersAndRestoresTheOldWallpaper() async throws {
        let desktop = try makeDesktop()
        let still = desktop.still(makeDefaults())
        try await use(still, on: desktop)
        let first = desktop.url
        try await use(still, on: desktop)
        XCTAssertNotEqual(first, desktop.url, "macOS ignores a changed file with the same name")
        XCTAssertEqual(desktop.files(in: "Stills").count, 1)

        try still.restore()
        XCTAssertEqual(desktop.url?.path, desktop.original.path)
        XCTAssertEqual(desktop.files(in: "Stills").count, 0)
    }

    func testRestoresFromOurCopyWhenTheOriginalIsDeleted() async throws {
        let desktop = try makeDesktop()
        let still = desktop.still(makeDefaults())
        try await use(still, on: desktop)
        try FileManager.default.removeItem(at: desktop.original)

        // Twice, because the second time the old wallpaper is our own copy.
        for _ in 1...2 {
            try still.restore()
            XCTAssertEqual(try String(contentsOf: XCTUnwrap(desktop.url), encoding: .utf8), "holiday")
            XCTAssertEqual(still.missingOriginals(), [])
            try await use(still, on: desktop)
            XCTAssertEqual(desktop.files(in: "Previous").count, 1)
        }
    }

    func testSaysSoWhenTheOldWallpaperIsGone() async throws {
        let desktop = try makeDesktop()
        let still = desktop.still(makeDefaults())
        try FileManager.default.removeItem(at: desktop.original)
        XCTAssertEqual(still.missingOriginals().map(\.path), [desktop.original.path])

        try await use(still, on: desktop)
        let ours = desktop.url
        XCTAssertThrowsError(try still.restore()) { XCTAssertTrue($0 is StillWallpaper.Lost) }
        XCTAssertEqual(desktop.url, ours)
        XCTAssertEqual(desktop.files(in: "Stills").count, 1, "still on screen, so its file must stay")
    }

    func testLeavesANewerChoiceAlone() async throws {
        let desktop = try makeDesktop()
        let still = desktop.still(makeDefaults())
        try await use(still, on: desktop)
        XCTAssertFalse(still.wasReplaced())
        desktop.url = URL(filePath: "/Users/someone/newer.jpg")
        XCTAssertTrue(still.wasReplaced())
        try still.restore()
        XCTAssertEqual(desktop.url?.path, "/Users/someone/newer.jpg")
        XCTAssertFalse(still.wasReplaced())
    }

    func testStillsOnlyChangeWhenTheLookDoes() async throws {
        let desktop = try makeDesktop()
        let still = desktop.still(makeDefaults())
        XCTAssertTrue(still.needsUpdate(on: desktop.screen, look: "a"))
        try await use(still, on: desktop)
        still.look = "a"
        XCTAssertFalse(still.needsUpdate(on: desktop.screen, look: "a"))
        XCTAssertTrue(still.needsUpdate(on: desktop.screen, look: "b"))
    }

    // MARK: Windows

    func testWallpaperSitsBetweenTheSystemWallpaperAndTheIcons() {
        let level = WallpaperWindow.desktopLevel.rawValue
        XCTAssertGreaterThan(level, Int(CGWindowLevelForKey(.desktopWindow)))
        XCTAssertLessThan(level, Int(CGWindowLevelForKey(.desktopIconWindow)))
    }
}
