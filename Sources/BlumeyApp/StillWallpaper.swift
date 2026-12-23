import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Sets a frame as the normal system wallpaper, and can put the old one back.
///
/// The system wallpaper is what shows on the lock screen and after Blumey quits,
/// and macOS picks light or dark menu bar text from it.
@MainActor
final class StillWallpaper {
    /// The parts of macOS this touches, replaceable in tests.
    struct System {
        var current: (NSScreen) -> URL? = { NSWorkspace.shared.desktopImageURL(for: $0) }
        var set: (URL, NSScreen) throws -> Void = {
            try NSWorkspace.shared.setDesktopImageURL($0, for: $1, options: [:])
        }
        var screens: () -> [NSScreen] = { NSScreen.screens }
    }

    private let folder: URL
    private let defaults: UserDefaults
    private let system: System
    private static let key = "previousWallpapers"

    init(
        folder: URL = URL.applicationSupportDirectory.appending(path: "Blumey/Stills"),
        defaults: UserDefaults = .standard, system: System = System()
    ) {
        self.folder = folder
        self.defaults = defaults
        self.system = system
    }

    /// The wallpaper each display had before, by display number.
    private var previous: [String: String] {
        get { defaults.dictionary(forKey: Self.key) as? [String: String] ?? [:] }
        set { defaults.set(newValue.isEmpty ? nil : newValue, forKey: Self.key) }
    }

    var isInUse: Bool { !previous.isEmpty }

    func use(_ image: CGImage, on screen: NSScreen, displayID: CGDirectDisplayID) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let old = system.current(screen)
        // macOS remembers wallpapers by file name, so each still needs a new one.
        let name = "\(displayID)-\(UUID().uuidString).png"
        let url = folder.appending(path: name)
        guard let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationAddImage(file, image, nil)
        guard CGImageDestinationFinalize(file) else { throw CocoaError(.fileWriteUnknown) }

        try system.set(url, screen)

        if let old, isOurs(old) {
            try? FileManager.default.removeItem(at: old)
        } else if let old {
            previous["\(displayID)"] = old.path
        }
    }

    func restore() throws {
        for screen in system.screens() {
            guard let id = screen.displayID, let path = previous["\(id)"] else { continue }
            let still = system.current(screen)
            // If the user has since picked another wallpaper, leave it alone.
            if let still, isOurs(still) {
                try system.set(URL(filePath: path), screen)
                try? FileManager.default.removeItem(at: still)
            }
            previous["\(id)"] = nil
        }
    }

    private func isOurs(_ url: URL) -> Bool {
        url.deletingLastPathComponent().standardizedFileURL.path == folder.standardizedFileURL.path
    }
}
