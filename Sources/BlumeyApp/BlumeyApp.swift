import AppKit
import GradientRenderer
import SwiftUI
import UniformTypeIdentifiers

/// Blumey lives in the menu bar and draws behind the desktop icons.
///
/// It starts up the AppKit way. SwiftUI's own `App` insists on having a window
/// to open, and Blumey has none.
@main
enum BlumeyApp {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.mainMenu = menu()
        // The app only keeps a weak reference to its delegate.
        withExtendedLifetime(delegate) { app.run() }
    }

    /// Never seen, but it is what makes copy, paste, undo and quit work from the
    /// keyboard.
    @MainActor private static func menu() -> NSMenu {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a")
        let blumey = NSMenu(title: "Blumey")
        blumey.addItem(withTitle: "Quit Blumey", action: #selector(NSApplication.terminate), keyEquivalent: "q")

        let menu = NSMenu()
        for part in [blumey, edit] {
            let item = NSMenuItem()
            item.submenu = part
            menu.addItem(item)
        }
        return menu
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private var wallpaper: WallpaperController?
    private var panel: PanelController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Info.plist says the same. This covers `swift run`, outside an app bundle.
        NSApp.setActivationPolicy(.accessory)
        do {
            let renderer = try GradientRenderer()
            wallpaper = WallpaperController(model: model, renderer: renderer)
            panel = PanelController(model: model, renderer: renderer, delegate: self)
            Screensaver.updateIfInstalled()
        } catch {
            let alert = NSAlert()
            alert.messageText = "Blumey can't draw on this Mac"
            alert.informativeText = "It needs a graphics chip that supports Metal. (\(error))"
            alert.runModal()
            NSApp.terminate(nil)
        }
    }

    /// Opening Blumey again while it runs shows the panel. A full menu bar can
    /// push the icon behind the notch, and macOS gives no sign that it did.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        panel?.show()
        return false
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if let seed = urls.lazy.compactMap(SeedLink.seed).first { model.show(seed) }
    }

    func saveImage() {
        guard let wallpaper else { return }
        do {
            let image = try wallpaper.currentImage()
            let dialog = NSSavePanel()
            dialog.allowedContentTypes = [.png]
            dialog.nameFieldStringValue = "blumey-\(model.seed.fileNameSafe).png"
            NSApp.activate()
            dialog.begin { [weak self] answer in
                guard answer == .OK, let url = dialog.url else { return }
                do { try image.writePNG(to: url) } catch { self?.show(error) }
            }
        } catch {
            show(error)
        }
    }

    func show(_ error: Error) {
        NSApp.activate()
        NSAlert(error: error).runModal()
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
                show(error)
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

extension String {
    /// Short, and without the characters that mean something in a path.
    var fileNameSafe: String {
        let clean = map { "/:\\".contains($0) || $0.isNewline ? "-" : $0 }.prefix(60)
        return clean.isEmpty ? "empty" : String(clean)
    }
}
