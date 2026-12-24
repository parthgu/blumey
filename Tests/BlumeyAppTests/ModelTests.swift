import AppKit
import BlumeyShared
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
        XCTAssertEqual(DailySeed.string(for: date, timeZone: TimeZone(identifier: "UTC")!), "12/23/2026")
        XCTAssertEqual(
            DailySeed.string(for: date, timeZone: TimeZone(identifier: "America/Los_Angeles")!), "12/22/2026")
        let january = Date(timeIntervalSince1970: 1_799_150_400)  // 2027-01-05 12:00 UTC
        XCTAssertEqual(
            DailySeed.string(for: january, timeZone: TimeZone(identifier: "UTC")!), "1/5/2027", "no padding")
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
        model.show("blumey")
        model.tuning.speed = 1.5
        model.pausesOnBattery = false
        model.showsOnLockScreen = true

        let next = AppModel(defaults: defaults)
        XCTAssertEqual(next.seed, "blumey")
        XCTAssertEqual(next.tuning.speed, 1.5)
        XCTAssertFalse(next.pausesOnBattery)
        XCTAssertTrue(next.showsOnLockScreen)

        next.show(nil)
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

    func testPreviousStepsBackThroughSeeds() {
        let defaults = makeDefaults()
        let model = AppModel(defaults: defaults)
        model.show("one")
        model.show("two")
        model.show("two")
        XCTAssertEqual(model.history, [nil, "one"], "showing the same seed again is not a step")

        let next = AppModel(defaults: defaults)
        next.goBack()
        XCTAssertEqual(next.customSeed, "one")
        next.goBack()
        XCTAssertNil(next.customSeed, "back to Daily")
        next.goBack()
        XCTAssertNil(next.customSeed)
    }

    func testTypingAWordIsOneStep() {
        let model = AppModel(defaults: makeDefaults())
        for text in ["b", "bl", "blu"] { model.type(text) }
        XCTAssertEqual(model.seed, "blu")
        XCTAssertEqual(model.history, [nil])
        model.finishTyping()
        model.type("blue")
        XCTAssertEqual(model.history, [nil, "blu"])
    }

    func testCustomRemembersItsSeedDuringDaily() {
        let model = AppModel(defaults: makeDefaults())
        model.showCustom()
        XCTAssertEqual(model.customSeed, "blumey", "something to start from")
        model.show("ada")
        model.show(nil)
        model.showCustom()
        XCTAssertEqual(model.customSeed, "ada")
    }

    func testFavourites() {
        let defaults = makeDefaults()
        let model = AppModel(defaults: defaults)
        model.toggleFavourite()
        XCTAssertEqual(model.favourites, [model.today], "a Daily favourite keeps the date")
        model.show("ada")
        XCTAssertFalse(model.isFavourite)
        model.toggleFavourite()
        XCTAssertEqual(AppModel(defaults: defaults).favourites, ["ada", model.today])
        model.toggleFavourite()
        XCTAssertEqual(model.favourites, [model.today])
    }

    func testFrameRate() {
        let model = AppModel(defaults: makeDefaults())
        XCTAssertEqual(model.frameRate, 60)
        model.conditions.isOnBattery = true
        XCTAssertEqual(model.frameRate, 30)
        model.conditions.isOnBattery = false
        model.frameRateCap = 30
        XCTAssertEqual(model.frameRate, 30)
    }

    func testResetKeepsGrain() {
        let model = AppModel(defaults: makeDefaults())
        model.tuning.grain = 2
        XCTAssertFalse(model.isTuned)
        model.tuning.tone = 0.5
        XCTAssertTrue(model.isTuned)
        model.resetTuning()
        XCTAssertEqual(model.tuning.tone, 0)
        XCTAssertEqual(model.tuning.grain, 2)
    }

    // MARK: Links

    func testLinksCarryAnySeed() throws {
        for seed in ["ada", "12/23/2026", "a b+c&d=e#f", "caf\u{e9} \u{1F30A}", "100%"] {
            let query = try XCTUnwrap(SeedLink.web(seed).query(percentEncoded: true))
            XCTAssertFalse(query.contains("+"), "servers read a plus as a space")
            let link = try XCTUnwrap(URL(string: "blumey://open?\(query)"))
            XCTAssertEqual(SeedLink.seed(in: link), seed)
        }
        XCTAssertEqual(SeedLink.web("ada").absoluteString, "https://blumey.app/?seed=ada")
    }

    func testLinksFromStrangersAreHarmless() throws {
        XCTAssertNil(SeedLink.seed(in: URL(string: "https://example.com/?seed=ada")!))
        XCTAssertNil(SeedLink.seed(in: URL(string: "blumey://quit")!))
        XCTAssertNil(SeedLink.seed(in: URL(string: "blumey://open?seed=")!))
        XCTAssertEqual(SeedLink.seed(in: URL(string: "blumey://open?seed=a%0Ab")!), "a b")
        let long = String(repeating: "x", count: 5000)
        XCTAssertEqual(SeedLink.seed(in: URL(string: "blumey://open?seed=\(long)")!)?.count, SeedLink.longest)
    }

    func testImageNamesAreSafe() {
        XCTAssertEqual("a/b:c".fileNameSafe, "a-b-c")
        XCTAssertEqual("".fileNameSafe, "empty")
        XCTAssertEqual(String(repeating: "x", count: 500).fileNameSafe.count, 60)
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
        try still.use(file, on: desktop.screen, displayID: desktop.id, look: "a")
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
        desktop.url = URL(filePath: "/Users/someone/newer.jpg")
        XCTAssertEqual(still.need(on: desktop.screen, displayID: desktop.id, look: "b"), .nothing)
        try still.restore()
        XCTAssertEqual(desktop.url?.path, "/Users/someone/newer.jpg")

        still.forget()
        XCTAssertEqual(
            still.need(on: desktop.screen, displayID: desktop.id, look: "b"), .new,
            "turning the switch on again is a clear request")
    }

    func testStillsOnlyChangeWhenTheLookDoes() async throws {
        let desktop = try makeDesktop()
        let still = desktop.still(makeDefaults())
        func need(_ look: String) -> StillWallpaper.Need {
            still.need(on: desktop.screen, displayID: desktop.id, look: look)
        }
        XCTAssertEqual(need("a"), .new)
        try await use(still, on: desktop)
        XCTAssertEqual(need("a"), .nothing)
        XCTAssertEqual(need("b"), .new)
    }

    /// macOS has a wallpaper for each Space, and only shows us the current one.
    func testEverySpaceIsPutRightWhenVisited() async throws {
        let desktop = try makeDesktop()
        let still = desktop.still(makeDefaults())
        func need() -> StillWallpaper.Need {
            still.need(on: desktop.screen, displayID: desktop.id, look: "a")
        }
        let untouched = desktop.url
        try await use(still, on: desktop)
        let outdated = desktop.url
        try await use(still, on: desktop)
        let latest = try XCTUnwrap(desktop.url)

        for other in [untouched, outdated] {
            desktop.url = other
            guard case .existing(let file) = need() else { return XCTFail("\(need())") }
            XCTAssertEqual(file.lastPathComponent, latest.lastPathComponent)
            try still.use(file, on: desktop.screen, displayID: desktop.id, look: "a")
            XCTAssertEqual(need(), .nothing)
        }

        // Turned off on one Space, then the others are visited.
        for other in [latest, latest, outdated] {
            desktop.url = other
            try still.restore()
            XCTAssertEqual(desktop.url?.path, desktop.original.path)
        }
    }

    // MARK: Windows

    func testWallpaperSitsBetweenTheSystemWallpaperAndTheIcons() {
        let level = WallpaperWindow.desktopLevel.rawValue
        XCTAssertGreaterThan(level, Int(CGWindowLevelForKey(.desktopWindow)))
        XCTAssertLessThan(level, Int(CGWindowLevelForKey(.desktopIconWindow)))
    }
}
