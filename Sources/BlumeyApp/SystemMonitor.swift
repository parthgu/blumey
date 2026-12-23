import AppKit
import IOKit.ps

/// Watches for lock, sleep, battery and Low Power Mode, and reports changes.
@MainActor
final class SystemMonitor {
    private(set) var conditions = SystemConditions() {
        didSet { if conditions != oldValue { onChange(conditions) } }
    }
    private let onChange: (SystemConditions) -> Void
    private var isSessionActive = true
    private var isScreenLocked = false

    init(onChange: @escaping (SystemConditions) -> Void) {
        self.onChange = onChange

        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, NSWorkspace.screensDidSleepNotification) { $0.conditions.isAsleep = true }
        observe(workspace, NSWorkspace.screensDidWakeNotification) { $0.conditions.isAsleep = false }
        // Fast user switching: another account has the screen.
        observe(workspace, NSWorkspace.sessionDidResignActiveNotification) {
            $0.isSessionActive = false
            $0.updateLock()
        }
        observe(workspace, NSWorkspace.sessionDidBecomeActiveNotification) {
            $0.isSessionActive = true
            $0.updateLock()
        }
        // macOS has no documented call for the lock screen. These two messages
        // have been sent by every version for many years.
        let system = DistributedNotificationCenter.default()
        observe(system, Notification.Name("com.apple.screenIsLocked")) {
            $0.isScreenLocked = true
            $0.updateLock()
        }
        observe(system, Notification.Name("com.apple.screenIsUnlocked")) {
            $0.isScreenLocked = false
            $0.updateLock()
        }
        observe(.default, .NSProcessInfoPowerStateDidChange) { $0.updatePower() }

        // Power source changes arrive through a C callback on the main run loop.
        let me = Unmanaged.passUnretained(self).toOpaque()
        if let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let monitor = Unmanaged<SystemMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.updatePower() }
        }, me)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }
        updatePower()
        onChange(conditions)
    }

    private func updateLock() {
        conditions.isLocked = isScreenLocked || !isSessionActive
    }

    private func updatePower() {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        let source = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String?
        var next = conditions
        next.isOnBattery = source == kIOPMBatteryPowerKey
        next.isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        conditions = next
    }

    /// The monitor lives as long as the app, so nothing is ever unregistered.
    private func observe(
        _ center: NotificationCenter, _ name: Notification.Name,
        _ change: @escaping @MainActor (SystemMonitor) -> Void
    ) {
        center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                if let self { change(self) }
            }
        }
    }
}
