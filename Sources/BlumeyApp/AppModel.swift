import Foundation
import GradientRenderer
import Observation

/// Everything the user can change, and why the wallpaper is or isn't moving.
/// Choices are saved as they are made.
@MainActor @Observable
final class AppModel {
    /// Nil means Daily: the seed is today's date.
    private(set) var customSeed: String? {
        didSet {
            defaults.set(customSeed, forKey: "seed")
            if let customSeed { lastCustom = customSeed }
        }
    }
    /// What Custom goes back to after a spell of Daily.
    private var lastCustom: String {
        didSet { defaults.set(lastCustom, forKey: "lastCustom") }
    }
    /// What was showing before, oldest first. Nil means Daily.
    private(set) var history: [String?] {
        didSet { defaults.set(try? JSONEncoder().encode(history), forKey: "history") }
    }
    /// Newest first.
    private(set) var favourites: [String] {
        didSet { defaults.set(favourites, forKey: "favourites") }
    }
    /// True from the first key press until the text is finished with, so that a
    /// whole word counts as one step in the history.
    @ObservationIgnored private var isTyping = false

    private(set) var today = DailySeed.string(for: .now)

    var tuning = Tuning() {
        didSet {
            // Keep the picture where it is when the speed changes.
            clockOffset += Date().timeIntervalSince1970 * (oldValue.speed - tuning.speed)
            defaults.set(
                [
                    "speed": tuning.speed, "flow": tuning.flow, "softness": tuning.softness,
                    "grain": tuning.grain, "tone": tuning.tone,
                ], forKey: "tuning")
        }
    }

    var isPausedByUser = false
    var pausesOnBattery: Bool {
        didSet { defaults.set(pausesOnBattery, forKey: "pausesOnBattery") }
    }
    /// The most frames a second the wallpaper may draw.
    var frameRateCap: Int {
        didSet { defaults.set(frameRateCap, forKey: "frameRateCap") }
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
    var frameRate: Int { conditions.isOnBattery ? min(30, frameRateCap) : frameRateCap }

    var pauseReason: PauseReason? {
        PauseReason.current(conditions, pausedByUser: isPausedByUser, pausesOnBattery: pausesOnBattery)
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        customSeed = defaults.string(forKey: "seed")
        lastCustom = defaults.string(forKey: "seed") ?? defaults.string(forKey: "lastCustom") ?? "blumey"
        history = defaults.data(forKey: "history").flatMap { try? JSONDecoder().decode([String?].self, from: $0) } ?? []
        favourites = defaults.stringArray(forKey: "favourites") ?? []
        frameRateCap = defaults.object(forKey: "frameRateCap") as? Int ?? 60
        pausesOnBattery = defaults.object(forKey: "pausesOnBattery") as? Bool ?? true
        showsOnLockScreen = defaults.bool(forKey: "showsOnLockScreen")
        if let saved = defaults.dictionary(forKey: "tuning") as? [String: Double] {
            tuning = Tuning(
                speed: saved["speed"] ?? 1, flow: saved["flow"] ?? 1,
                softness: saved["softness"] ?? 1, grain: saved["grain"] ?? 1, tone: saved["tone"] ?? 0)
        }
        clockOffset = 0
    }

    /// Called at midnight, after sleep and when the clock or time zone changes.
    func refreshDate() {
        let date = DailySeed.string(for: .now)
        if date != today { today = date }
    }

    /// Puts the sliders back. Grain is a setting, so it stays.
    func resetTuning() {
        tuning = Tuning(grain: tuning.grain)
        clockOffset = 0
    }

    var isTuned: Bool { tuning != Tuning(grain: tuning.grain) }

    // MARK: Choosing a seed

    /// Shows a seed, or Daily for nil, and remembers what was there before.
    func show(_ seed: String?) {
        isTyping = false
        guard seed != customSeed else { return }
        remember()
        customSeed = seed
    }

    func type(_ text: String) {
        guard text != seed else { return }
        if !isTyping { remember() }
        isTyping = true
        customSeed = text
    }

    func finishTyping() { isTyping = false }

    func showCustom() {
        if customSeed == nil { show(lastCustom) }
    }

    func shuffle() { show(randomWord()) }

    func goBack() {
        isTyping = false
        guard let last = history.popLast() else { return }
        customSeed = last
    }

    private func remember() {
        history = (history + [customSeed]).suffix(50)
    }

    // MARK: Favourites

    var isFavourite: Bool { favourites.contains(seed) }

    /// On a Daily seed this keeps the date, so the day can be had again.
    func toggleFavourite() {
        if isFavourite { removeFavourite(seed) } else { favourites.insert(seed, at: 0) }
    }

    func removeFavourite(_ seed: String) {
        favourites.removeAll { $0 == seed }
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
