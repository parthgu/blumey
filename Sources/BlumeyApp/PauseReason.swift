/// What the Mac is doing that could make drawing pointless or wasteful.
struct SystemConditions: Equatable {
    var isLocked = false
    var isAsleep = false
    var isOnBattery = false
    var isLowPowerMode = false
}

/// Why the wallpaper is standing still. Being covered by windows is handled by
/// each display's own view, because it differs from display to display.
enum PauseReason: Equatable {
    case user, asleep, locked, lowPowerMode, battery

    static func current(
        _ conditions: SystemConditions, pausedByUser: Bool, pausesOnBattery: Bool
    ) -> PauseReason? {
        if pausedByUser { return .user }
        if conditions.isAsleep { return .asleep }
        if conditions.isLocked { return .locked }
        if conditions.isLowPowerMode { return .lowPowerMode }
        if conditions.isOnBattery && pausesOnBattery { return .battery }
        return nil
    }

    var label: String {
        switch self {
        case .user: "Paused"
        case .asleep: "Paused: display asleep"
        case .locked: "Paused: screen locked"
        case .lowPowerMode: "Paused: Low Power Mode"
        case .battery: "Paused: on battery"
        }
    }
}
