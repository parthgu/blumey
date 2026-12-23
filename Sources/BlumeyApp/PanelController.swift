import AppKit
import GradientRenderer
import SwiftUI

/// The menu bar icon and the panel under it.
@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    private let model: AppModel
    private let renderer: GradientRenderer
    private unowned let delegate: AppDelegate
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var panel: Panel?
    private var clicks: Any?
    private var closedAt = Date.distantPast

    init(model: AppModel, renderer: GradientRenderer, delegate: AppDelegate) {
        self.model = model
        self.renderer = renderer
        self.delegate = delegate
        super.init()
        guard let button = item.button else { return }
        button.image = NSImage(systemSymbolName: "circle.bottomhalf.filled", accessibilityDescription: "Blumey")
        button.target = self
        button.action = #selector(toggle)
        button.sendAction(on: .leftMouseDown)
    }

    @objc private func toggle() {
        // The click on the icon that closed the panel must not open it again.
        guard Date().timeIntervalSince(closedAt) > 0.25 else { return }
        if panel == nil { show() } else { close() }
    }

    func show() {
        if let panel {
            panel.makeKeyAndOrderFront(nil)
            return
        }
        let icon = icon
        var iconFrame: NSRect?
        if case .at(let frame) = icon { iconFrame = frame }
        let screen = iconFrame.flatMap { frame in NSScreen.screens.first { $0.frame.intersects(frame) } }
            ?? NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        guard let screen else { return }

        // Built fresh each time, so a closed panel costs nothing.
        let view = NSHostingView(
            rootView: PanelView(
                model: model, delegate: delegate, renderer: renderer,
                displayShape: min(4, max(0.5, screen.frame.width / screen.frame.height)),
                isIconHidden: icon == .behindNotch))
        let panel = Panel(content: view)
        panel.setContentSize(view.fittingSize)
        panel.setFrameOrigin(Self.origin(for: panel.frame.size, icon: iconFrame, in: screen.visibleFrame))
        panel.delegate = self
        self.panel = panel
        panel.makeKeyAndOrderFront(nil)
        // Nothing is selected until the user picks something.
        panel.makeFirstResponder(nil)
        item.button?.highlight(true)

        clicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    func close() {
        guard let panel else { return }
        self.panel = nil
        closedAt = Date()
        model.finishTyping()
        if let clicks { NSEvent.removeMonitor(clicks) }
        clicks = nil
        item.button?.highlight(false)
        panel.delegate = nil
        panel.close()
    }

    func windowDidResignKey(_ notification: Notification) { close() }

    private enum Icon: Equatable {
        case at(NSRect)
        /// A full menu bar has pushed it out of sight. macOS gives no error for
        /// that: the icon just ends up behind the notch.
        case behindNotch
        /// Out of sight for a passing reason, such as a full-screen app.
        case unseen
    }

    private var icon: Icon {
        guard let window = item.button?.window, let screen = window.screen else { return .unseen }
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea,
            window.frame.minX < right.minX, window.frame.maxX > left.maxX
        {
            return .behindNotch
        }
        return window.occlusionState.contains(.visible) ? .at(window.frame) : .unseen
    }

    /// Centred under the icon, or in the top right corner without one.
    static func origin(for size: NSSize, icon: NSRect?, in area: NSRect) -> NSPoint {
        let gap = 8.0
        let x = icon.map { $0.midX - size.width / 2 } ?? .infinity
        return NSPoint(
            x: max(area.minX + gap, min(area.maxX - size.width - gap, x)).rounded(),
            y: max(area.minY + gap, area.maxY - size.height - gap).rounded())
    }
}

/// Takes typing without bringing Blumey to the front, as a menu would.
final class Panel: NSPanel {
    init(content: NSView) {
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        contentView = content
        title = "Blumey"
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { true }

    /// Taking the content out first stops the preview's drawing signal, which
    /// would otherwise keep a closed panel in memory.
    override func close() {
        contentView = nil
        super.close()
    }

    /// Escape.
    override func cancelOperation(_ sender: Any?) {
        (delegate as? PanelController)?.close()
    }
}
