import AppKit

/// Puts the screensaver that comes inside the app where macOS looks for them.
enum Screensaver {
    /// Nil outside an app bundle, as under `swift run`.
    private static let bundled = Bundle.main.builtInPlugInsURL
        .flatMap { Bundle(url: $0.appending(path: "Blumey.saver"))?.bundleURL }
    private static let installed = URL.homeDirectory.appending(path: "Library/Screen Savers/Blumey.saver")

    static var isInstalled: Bool { FileManager.default.fileExists(atPath: installed.path) }

    static func install() throws {
        guard let bundled else { throw CocoaError(.fileNoSuchFile) }
        try copy(from: bundled, to: installed)
    }

    /// An installed copy doesn't change when the app does, so bring it along.
    static func updateIfInstalled() {
        guard let bundled, isInstalled,
            !FileManager.default.contentsEqual(atPath: bundled.path, andPath: installed.path)
        else { return }
        do { try copy(from: bundled, to: installed) } catch { NSLog("Blumey could not update its screensaver: \(error)") }
    }

    /// Copies next to the old one and then swaps, so there is never half of one.
    static func copy(from source: URL, to target: URL) throws {
        let files = FileManager.default
        let folder = target.deletingLastPathComponent()
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        let fresh = folder.appending(path: ".\(UUID().uuidString).saver")
        do {
            try files.copyItem(at: source, to: fresh)
            _ = try files.replaceItemAt(target, withItemAt: fresh)
        } catch {
            try? files.removeItem(at: fresh)
            throw error
        }
    }

    /// Only the user can choose a screensaver. The most an app can do is open the
    /// right page.
    @MainActor static func openSettings() {
        // macOS 26 moved screensavers into the Wallpaper page.
        var page = "com.apple.ScreenSaver-Settings.extension"
        if #available(macOS 26, *) { page = "com.apple.Wallpaper-Settings.extension" }
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:\(page)")!)
    }
}
