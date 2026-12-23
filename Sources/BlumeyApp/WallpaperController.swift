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
    private var stillUpdate: Task<Void, Never>?

    init(model: AppModel) throws {
        self.model = model
        renderer = try GradientRenderer()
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
            MainActor.assumeIsolated {
                self?.matchDisplays()
                self?.updateStillsSoon()
            }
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
            updateStillsSoon()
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

    // MARK: Lock screen

    /// Everything that decides what a still looks like, apart from the moment.
    private var look: String { "\(model.seed) \(model.tuning)" }

    /// Wallpapers that turning this on would replace for good.
    var missingOriginals: [URL] { still.missingOriginals() }

    func showOnLockScreen() async throws {
        model.showsOnLockScreen = true
        do {
            try await updateStills()
        } catch {
            model.showsOnLockScreen = false
            throw error
        }
    }

    func removeFromLockScreen() throws {
        model.showsOnLockScreen = false
        try still.restore()
    }

    /// Waits for typing and dragging to finish before making new stills.
    private func updateStillsSoon() {
        stillUpdate?.cancel()
        guard model.showsOnLockScreen else { return }
        stillUpdate = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, let self else { return }
            if still.wasReplaced() {
                still.forget()
                model.showsOnLockScreen = false
                return
            }
            do {
                try await updateStills()
            } catch {
                // The last still stays in place, and the next change tries again.
                NSLog("Blumey could not update the lock screen: \(error)")
            }
        }
    }

    private func updateStills() async throws {
        let look = look
        for screen in NSScreen.screens where still.needsUpdate(on: screen, look: look) {
            guard let id = screen.displayID, let window = windows[id] else { continue }
            let pixels = screen.convertRectToBacking(screen.frame).size
            let image = try window.gradient.currentFrame(width: Int(pixels.width), height: Int(pixels.height))
            let file = try await still.write(image, displayID: id)
            // Things may have changed while the file was being written.
            guard model.showsOnLockScreen, look == self.look else {
                try? FileManager.default.removeItem(at: file)
                return
            }
            try still.use(file, on: screen, displayID: id)
        }
        still.look = look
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
