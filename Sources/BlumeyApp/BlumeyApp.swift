import AppKit
import SwiftUI

/// Blumey lives in the menu bar and draws behind the desktop icons.
@main
struct BlumeyApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra("Blumey", systemImage: "circle.bottomhalf.filled") {
            BlumeyMenu(model: delegate.model, delegate: delegate)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private var wallpaper: WallpaperController?
    private var adjustWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Info.plist says the same. This covers `swift run`, outside an app bundle.
        NSApp.setActivationPolicy(.accessory)
        do {
            wallpaper = try WallpaperController(model: model)
        } catch {
            let alert = NSAlert()
            alert.messageText = "Blumey can't draw on this Mac"
            alert.informativeText = "It needs a graphics chip that supports Metal. (\(error))"
            alert.runModal()
            NSApp.terminate(nil)
        }
    }

    /// Opening Blumey again while it runs shows its window. A full menu bar can
    /// push the icon behind the notch, and macOS gives no sign that it did.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showAdjustWindow()
        return false
    }

    func showAdjustWindow() {
        if adjustWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: AdjustView(model: model, delegate: self)))
            window.title = "Blumey"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            adjustWindow = window
        }
        NSApp.activate()
        adjustWindow?.makeKeyAndOrderFront(nil)
    }

    /// The Show on Lock Screen switch.
    var showsOnLockScreen: Binding<Bool> {
        Binding { [model] in
            model.showsOnLockScreen
        } set: { [weak self] isOn in
            self?.setShowsOnLockScreen(isOn)
        }
    }

    private func setShowsOnLockScreen(_ isOn: Bool) {
        guard let wallpaper else { return }
        if isOn, let missing = wallpaper.missingOriginals.first, !confirmReplacing(missing) { return }
        Task {
            do {
                if isOn {
                    try await wallpaper.showOnLockScreen()
                } else {
                    try wallpaper.removeFromLockScreen()
                }
            } catch {
                NSApp.activate()
                NSAlert(error: error).runModal()
            }
        }
    }

    private func confirmReplacing(_ missing: URL) -> Bool {
        let alert = NSAlert()
        alert.messageText = "Blumey won't be able to put your current wallpaper back"
        alert.informativeText = """
            Its file has been moved or deleted. It was at \((missing.path as NSString).abbreviatingWithTildeInPath). \
            macOS is showing a saved copy.
            """
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Replace It")
        NSApp.activate()
        return alert.runModal() == .alertSecondButtonReturn
    }
}

private struct BlumeyMenu: View {
    @Bindable var model: AppModel
    let delegate: AppDelegate

    var body: some View {
        Text(model.seed.isEmpty ? "Empty seed" : String(model.seed.prefix(40)))
        if let reason = model.pauseReason {
            Text(reason.label)
        }
        Divider()
        Button(model.isPausedByUser ? "Resume" : "Pause") { model.isPausedByUser.toggle() }
        Toggle("Pause on Battery", isOn: $model.pausesOnBattery)
        Divider()
        Button("Shuffle") { model.shuffle() }
        Button("Daily") { model.customSeed = nil }
            .disabled(model.customSeed == nil)
        Button("Adjust…") { delegate.showAdjustWindow() }
        Divider()
        Toggle("Show on Lock Screen", isOn: delegate.showsOnLockScreen)
        Divider()
        Button("Quit Blumey") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
