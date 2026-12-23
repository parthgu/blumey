import AppKit
import BlumeyShared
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
    private var shared: SharedLook?

    init(model: AppModel, renderer: GradientRenderer) {
        self.model = model
        self.renderer = renderer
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
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateStillsSoon() }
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
            share(
                SharedLook(
                    customSeed: model.customSeed, tuning: tuning, clockOffset: offset, frameRate: frameRate))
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

    /// What the main display shows right now, at its full size.
    func currentImage() throws -> CGImage {
        guard let screen = NSScreen.main ?? NSScreen.screens.first, let id = screen.displayID, let window = windows[id]
        else { throw CocoaError(.featureUnsupported) }
        return try image(of: window, on: screen)
    }

    private func image(of window: WallpaperWindow, on screen: NSScreen) throws -> CGImage {
        let pixels = screen.convertRectToBacking(screen.frame).size
        return try window.gradient.currentFrame(width: Int(pixels.width), height: Int(pixels.height))
    }

    /// Leaves the look where the screensaver can find it.
    private func share(_ look: SharedLook) {
        guard look != shared else { return }
        do {
            try look.save()
            shared = look
        } catch {
            NSLog("Blumey could not share its look with the screensaver: \(error)")
        }
    }

    // MARK: Lock screen

    /// Everything that decides what a still looks like, apart from the moment.
    private var look: String { "\(model.seed) \(model.tuning)" }

    /// Wallpapers that turning this on would replace for good.
    var missingOriginals: [URL] { still.missingOriginals() }

    func showOnLockScreen() async throws {
        model.showsOnLockScreen = true
        still.forget()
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

    /// Waits for typing, dragging and hurried changes of Space to finish.
    private func updateStillsSoon() {
        stillUpdate?.cancel()
        stillUpdate = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled, let self else { return }
            do {
                if model.showsOnLockScreen { try await updateStills() } else { try still.restore() }
            } catch {
                // What is there stays in place, and the next change tries again.
                NSLog("Blumey could not update the system wallpaper: \(error)")
            }
        }
    }

    private func updateStills() async throws {
        let look = look
        for screen in NSScreen.screens {
            guard let id = screen.displayID, let window = windows[id], window.isOnCurrentSpace else { continue }
            switch still.need(on: screen, displayID: id, look: look) {
            case .nothing: break
            case .existing(let file): try still.use(file, on: screen, displayID: id, look: look)
            case .new:
                let file = try await still.write(image(of: window, on: screen), displayID: id)
                // Things may have changed while the file was being written.
                guard model.showsOnLockScreen, look == self.look, window.isOnCurrentSpace else {
                    try? FileManager.default.removeItem(at: file)
                    return
                }
                try still.use(file, on: screen, displayID: id, look: look)
            }
        }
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

    /// False on a full-screen app's Space, which has no desktop to look after.
    var isOnCurrentSpace: Bool {
        let list = CGWindowListCopyWindowInfo(.optionIncludingWindow, CGWindowID(windowNumber)) as? [[String: Any]]
        return list?.first?[kCGWindowIsOnscreen as String] as? Bool ?? false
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
