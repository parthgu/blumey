import Foundation
import GradientRenderer
import Observation

/// Everything the user can change, and why the wallpaper is or isn't moving.
/// Choices are saved as they are made.
@MainActor @Observable
final class AppModel {
    /// Nil means Daily: the seed is today's date.
    var customSeed: String? {
        didSet { defaults.set(customSeed, forKey: "seed") }
    }
    private(set) var today = DailySeed.string(for: .now)

    var tuning = Tuning() {
        didSet {
            // Keep the picture where it is when the speed changes.
            clockOffset += Date().timeIntervalSince1970 * (oldValue.speed - tuning.speed)
            defaults.set(
                ["speed": tuning.speed, "flow": tuning.flow, "softness": tuning.softness, "grain": tuning.grain],
                forKey: "tuning")
        }
    }

    var isPausedByUser = false
    var pausesOnBattery: Bool {
        didSet { defaults.set(pausesOnBattery, forKey: "pausesOnBattery") }
    }
    var conditions = SystemConditions()

    /// Keeps a still frame as the system wallpaper, which the lock screen shows.
    var showsOnLockScreen: Bool {
        didSet { defaults.set(showsOnLockScreen, forKey: "showsOnLockScreen") }
    }

    /// Added to the wall clock by every display. At zero, the picture matches
    /// every other Mac with the same seed and settings.
    private(set) var clockOffset = 0.0

    var seed: String { customSeed ?? today }

    /// Only matters on battery when the user has chosen to keep it moving there.
    var frameRate: Int { conditions.isOnBattery ? 30 : 60 }

    var pauseReason: PauseReason? {
        PauseReason.current(conditions, pausedByUser: isPausedByUser, pausesOnBattery: pausesOnBattery)
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        customSeed = defaults.string(forKey: "seed")
        pausesOnBattery = defaults.object(forKey: "pausesOnBattery") as? Bool ?? true
        showsOnLockScreen = defaults.bool(forKey: "showsOnLockScreen")
        if let saved = defaults.dictionary(forKey: "tuning") as? [String: Double] {
            tuning = Tuning(
                speed: saved["speed"] ?? 1, flow: saved["flow"] ?? 1,
                softness: saved["softness"] ?? 1, grain: saved["grain"] ?? 1)
        }
        clockOffset = 0
    }

    /// Called at midnight, after sleep and when the clock or time zone changes.
    func refreshDate() {
        let date = DailySeed.string(for: .now)
        if date != today { today = date }
    }

    func resetTuning() {
        tuning = Tuning()
        clockOffset = 0
    }

    func shuffle() {
        customSeed = randomWord()
    }

    /// A made-up word, short enough to say out loud and share.
    private func randomWord() -> String {
        let starts = ["b", "br", "c", "d", "f", "fl", "g", "h", "k", "l", "m", "n", "p", "r", "s", "st", "t", "v", "z"]
        let vowels = ["a", "e", "i", "o", "u"]
        let ends = ["", "", "l", "m", "n", "r", "s"]
        return (0..<Int.random(in: 2...3)).map { _ in starts.randomElement()! + vowels.randomElement()! }
            .joined() + ends.randomElement()!
    }
}

enum DailySeed {
    /// The local date, such as 2026-12-22, whatever calendar the Mac uses.
    static func string(for date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let day = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", day.year!, day.month!, day.day!)
    }
}
