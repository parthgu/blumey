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
        /// Fails when the file is missing.
        var set: (URL, NSScreen) throws -> Void = {
            try NSWorkspace.shared.setDesktopImageURL($0, for: $1, options: [:])
        }
        var screens: () -> [NSScreen] = { NSScreen.screens }
    }

    /// The old wallpaper can't be put back.
    struct Lost: LocalizedError {
        var path: String?
        var errorDescription: String? { "Your old wallpaper is no longer on this Mac" }
        var recoverySuggestion: String? {
            (path.map { "It was at \(($0 as NSString).abbreviatingWithTildeInPath). " } ?? "")
                + "Pick another one in System Settings, under Wallpaper."
        }
    }

    private let stills: URL
    private let copies: URL
    private let defaults: UserDefaults
    private let system: System

    init(
        folder: URL = URL.applicationSupportDirectory.appending(path: "Blumey"),
        defaults: UserDefaults = .standard, system: System = System()
    ) {
        stills = folder.appending(path: "Stills")
        copies = folder.appending(path: "Previous")
        self.defaults = defaults
        self.system = system
    }

    /// The wallpaper each display had before, by display number.
    private var previous: [String: String] {
        get { defaults.dictionary(forKey: "previousWallpapers") as? [String: String] ?? [:] }
        set { defaults.set(newValue.isEmpty ? nil : newValue, forKey: "previousWallpapers") }
    }

    /// The seed and settings of the stills in use.
    var look: String? {
        get { defaults.string(forKey: "stillLook") }
        set { defaults.set(newValue, forKey: "stillLook") }
    }

    // MARK: Questions

    /// Wallpapers on screen now whose files are gone. macOS keeps showing a
    /// picture after its file is deleted, but can't be told to show it again.
    func missingOriginals() -> [URL] {
        system.screens().compactMap(system.current).filter {
            !isOurs($0) && !FileManager.default.fileExists(atPath: $0.path)
        }
    }

    /// True when the user has picked another wallpaper since we set ours.
    func wasReplaced() -> Bool {
        system.screens().contains { screen in
            guard let id = screen.displayID, let now = system.current(screen) else { return false }
            return previous["\(id)"] != nil && !isOurs(now)
        }
    }

    func needsUpdate(on screen: NSScreen, look: String) -> Bool {
        guard let now = system.current(screen), isOurs(now) else { return true }
        return look != self.look
    }

    // MARK: Changes

    /// Saves a frame as a file. It takes a moment, so it stays off the main thread.
    func write(_ image: CGImage, displayID: CGDirectDisplayID) async throws -> URL {
        // macOS remembers wallpapers by file name, so each still needs a new one.
        let url = stills.appending(path: "\(displayID)-\(UUID().uuidString).png")
        try FileManager.default.createDirectory(at: stills, withIntermediateDirectories: true)
        try await Task.detached {
            guard let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
            else { throw CocoaError(.fileWriteUnknown) }
            CGImageDestinationAddImage(file, image, nil)
            guard CGImageDestinationFinalize(file) else { throw CocoaError(.fileWriteUnknown) }
        }.value
        return url
    }

    func use(_ still: URL, on screen: NSScreen, displayID: CGDirectDisplayID) throws {
        let old = system.current(screen)
        if let old, !isOurs(old) {
            keepCopy(of: old, for: "\(displayID)")
            previous["\(displayID)"] = old.path
        }
        try system.set(still, screen)
        if let old, isOurs(old) {
            try? FileManager.default.removeItem(at: old)
        }
    }

    /// Puts the old wallpapers back, from our copy if the original is gone.
    func restore() throws {
        var lost: Lost?
        let records = previous
        for screen in system.screens() {
            guard let id = screen.displayID else { continue }
            defer { previous["\(id)"] = nil }
            // If the user has since picked another wallpaper, leave it alone.
            guard let still = system.current(screen), isOurs(still) else { continue }

            // A display's number can change when it is plugged in again.
            let key = records["\(id)"] != nil ? "\(id)" : records.keys.sorted().first
            guard let key, let path = records[key] else {
                lost = Lost()
                continue
            }
            let choices = [URL(filePath: path), copy(of: path, for: key)]
            if choices.contains(where: { (try? system.set($0, screen)) != nil }) {
                try? FileManager.default.removeItem(at: still)
            } else {
                lost = Lost(path: path)
            }
        }
        if let lost { throw lost }
    }

    /// Stops tracking the old wallpapers, leaving what is on screen alone.
    func forget() {
        previous = [:]
    }

    // MARK: Files

    private func copy(of path: String, for key: String) -> URL {
        copies.appending(path: "\(key)-\((path as NSString).lastPathComponent)")
    }

    /// People tidy their Downloads folder, so don't count on the original staying.
    private func keepCopy(of url: URL, for key: String) {
        // Already a copy of ours, from the last time one was put back.
        guard !contains(copies, url) else { return }
        // A folder means the wallpaper rotates. That is too much to copy.
        guard (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true else { return }
        let files = FileManager.default
        for name in (try? files.contentsOfDirectory(atPath: copies.path)) ?? [] where name.hasPrefix("\(key)-") {
            try? files.removeItem(at: copies.appending(path: name))
        }
        try? files.createDirectory(at: copies, withIntermediateDirectories: true)
        try? files.copyItem(at: url, to: copy(of: url.path, for: key))
    }

    private func isOurs(_ url: URL) -> Bool { contains(stills, url) }

    private func contains(_ folder: URL, _ url: URL) -> Bool {
        url.deletingLastPathComponent().standardizedFileURL.path == folder.standardizedFileURL.path
    }
}
