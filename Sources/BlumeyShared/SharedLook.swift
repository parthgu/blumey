import Foundation
import GradientRenderer

/// What the wallpaper looks like right now, left in a file for the screensaver.
///
/// macOS runs screensavers inside a locked-down helper of its own. It may read
/// files but not write them, and it can't see another app's settings.
public struct SharedLook: Codable, Equatable, Sendable {
    /// Nil means Daily, so the screensaver works out the date for itself.
    public var customSeed: String?
    public var tuning: Tuning
    /// See `GradientView.clockOffset`. With it, both show the same moment.
    public var clockOffset: Double
    public var frameRate: Int

    public init(customSeed: String? = nil, tuning: Tuning = Tuning(), clockOffset: Double = 0, frameRate: Int = 60) {
        self.customSeed = customSeed
        self.tuning = tuning
        self.clockOffset = clockOffset
        self.frameRate = frameRate
    }

    public var seed: String { customSeed ?? DailySeed.string(for: .now) }

    /// The helper has a home folder of its own, so ask the system for the real one.
    public static var file: URL {
        let home = getpwuid(getuid()).map { String(cString: $0.pointee.pw_dir) } ?? NSHomeDirectory()
        return URL(filePath: home).appending(path: "Library/Application Support/Blumey/screensaver.json")
    }

    public func save(to file: URL = file) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: file, options: .atomic)
    }

    /// Daily at normal settings if the app has never run.
    public static func load(from file: URL = file) -> SharedLook {
        (try? JSONDecoder().decode(SharedLook.self, from: Data(contentsOf: file))) ?? SharedLook()
    }
}
