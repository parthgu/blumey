import AppKit
import GradientRenderer

/// Keeps one wallpaper window on every display, all showing the same picture.
@MainActor
final class WallpaperController {
    private let model: AppModel
    private let renderer: GradientRenderer
    private let still = StillWallpaper()
    private var windows: [CGDirectDisplayID: WallpaperWindow] = [:]
    private var monitor: SystemMonitor?

    init(model: AppModel) throws {
        self.model = model
        renderer = try GradientRenderer()
        model.hasStill = still.isInUse
        monitor = SystemMonitor { [weak model] in model?.conditions = $0 }

        let center = NotificationCenter.default
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak model] _ in
                MainActor.assumeIsolated { model?.refreshDate() }
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak model] _ in
            MainActor.assumeIsolated { model?.refreshDate() }
        }
        center.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.matchDisplays() }
        }
        matchDisplays()
        follow()
    }

    /// Adds, moves and removes windows until they match the connected displays.
    private func matchDisplays() {
        var unused = windows
        for screen in NSScreen.screens {
            guard let id = screen.displayID else { continue }
            if let window = unused.removeValue(forKey: id) {
                window.setFrame(screen.frame, display: true)
            } else {
                let view = GradientView(seed: model.seed, renderer: renderer)
                view.clockOffset = model.clockOffset
                view.tuning = model.tuning
                view.frameRate = model.frameRate
                view.isPaused = model.pauseReason != nil
                windows[id] = WallpaperWindow(screen: screen, view: view)
            }
        }
        for (id, window) in unused {
            window.close()
            windows[id] = nil
        }
    }

    /// Applies the model to every window, now and after each change.
    private func follow() {
        withObservationTracking {
            // Read everything first. Only values read here are watched, and there
            // may be no windows to read them for yet.
            let (seed, tuning, offset) = (model.seed, model.tuning, model.clockOffset)
            let (frameRate, isPaused) = (model.frameRate, model.pauseReason != nil)
            for window in windows.values {
                window.gradient.clockOffset = offset
                window.gradient.tuning = tuning
                window.gradient.seed = seed
                window.gradient.frameRate = frameRate
                window.gradient.isPaused = isPaused
            }
        } onChange: { [weak self] in
            // This runs just before the value changes, so look again afterwards.
            Task { @MainActor in self?.follow() }
        }
    }

    // MARK: Still image

    func useAsSystemWallpaper() throws {
        for screen in NSScreen.screens {
            guard let id = screen.displayID, let window = windows[id] else { continue }
            let pixels = screen.convertRectToBacking(screen.frame).size
            let image = try window.gradient.currentFrame(width: Int(pixels.width), height: Int(pixels.height))
            try still.use(image, on: screen, displayID: id)
        }
        model.hasStill = still.isInUse
    }

    func restoreSystemWallpaper() throws {
        try still.restore()
        model.hasStill = still.isInUse
    }
}

/// A window that behaves like the desktop picture: behind the icons, on every
/// Space, and invisible to the mouse.
final class WallpaperWindow: NSWindow {
    let gradient: GradientView

    /// Just under the desktop icons, and above the system's own wallpaper.
    static let desktopLevel = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) - 1)

    init(screen: NSScreen, view: GradientView) {
        gradient = view
        super.init(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        level = Self.desktopLevel
        // Stationary keeps it still in Mission Control, like the real desktop.
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        isExcludedFromWindowsMenu = true
        canHide = false
        hasShadow = false
        animationBehavior = .none
        backgroundColor = .black
        contentView = view
        setFrame(screen.frame, display: true)
        orderFrontRegardless()
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Windows are normally pushed below the menu bar. A wallpaper is not.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }
}
