import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Sets a frame as the normal system wallpaper, and can put the old one back.
///
/// The system wallpaper is what shows on the lock screen and after Blumey quits,
/// and macOS picks light or dark menu bar text from it.
///
/// macOS keeps a wallpaper for every Space, and an app can only read and change
/// the one being looked at. So nothing here is ever finished: each Space has to
/// be put right when the user arrives on it.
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

    /// The wallpaper each display had before, by display number. Kept after they
    /// are put back, for the Spaces that have not been visited since.
    private var previous: [String: String] {
        get { defaults.dictionary(forKey: "previousWallpapers") as? [String: String] ?? [:] }
        set { defaults.set(newValue.isEmpty ? nil : newValue, forKey: "previousWallpapers") }
    }

    /// The seed and settings of each display's still.
    private var looks: [String: String] {
        get { defaults.dictionary(forKey: "stillLooks") as? [String: String] ?? [:] }
        set { defaults.set(newValue, forKey: "stillLooks") }
    }

    // MARK: Questions

    /// Wallpapers on screen now whose files are gone. macOS keeps showing a
    /// picture after its file is deleted, but can't be told to show it again.
    func missingOriginals() -> [URL] {
        system.screens().compactMap(system.current).filter {
            !isOurs($0) && !FileManager.default.fileExists(atPath: $0.path)
        }
    }

    enum Need: Equatable {
        case nothing
        /// The current still exists, but this Space doesn't show it yet.
        case existing(URL)
        case new
    }

    /// What the Space on this display needs in order to show `look`.
    func need(on screen: NSScreen, displayID: CGDirectDisplayID, look: String) -> Need {
        let now = system.current(screen)
        // Not ours, and not the one we replaced: someone chose it, so leave it.
        if let now, !isOurs(now), let known = previous["\(displayID)"], known != now.path { return .nothing }
        guard looks["\(displayID)"] == look, let latest = files(of: displayID).first else { return .new }
        return now?.lastPathComponent == latest.lastPathComponent ? .nothing : .existing(latest)
    }

    // MARK: Changes

    /// Saves a frame as a file. It takes a moment, so it stays off the main thread.
    func write(_ image: CGImage, displayID: CGDirectDisplayID) async throws -> URL {
        // macOS remembers wallpapers by file name, so each still needs a new one.
        let url = stills.appending(path: "\(displayID)-\(UUID().uuidString).png")
        try FileManager.default.createDirectory(at: stills, withIntermediateDirectories: true)
        try await Task.detached { try image.writePNG(to: url) }.value
        return url
    }

    func use(_ still: URL, on screen: NSScreen, displayID: CGDirectDisplayID, look: String) throws {
        let old = system.current(screen)
        if let old, !isOurs(old) {
            keepCopy(of: old, for: "\(displayID)")
            previous["\(displayID)"] = old.path
        }
        try system.set(still, screen)
        looks["\(displayID)"] = look
        for file in files(of: displayID) where file.lastPathComponent != still.lastPathComponent {
            try? FileManager.default.removeItem(at: file)
        }
    }

    /// Puts the old wallpapers back on the Spaces being looked at, from our copy
    /// if the original is gone.
    func restore() throws {
        var lost: Lost?
        for screen in system.screens() {
            guard let id = screen.displayID else { continue }
            // If the user has since picked another wallpaper, leave it alone.
            guard let still = system.current(screen), isOurs(still) else { continue }

            // A display's number can change when it is plugged in again.
            let key = previous["\(id)"] != nil ? "\(id)" : previous.keys.sorted().first
            guard let key, let path = previous[key] else {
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

    /// Starts over, so that whatever is on screen counts as the old wallpaper.
    func forget() {
        previous = [:]
    }

    // MARK: Files

    /// Our stills for a display. There is only ever one, except while changing it.
    private func files(of displayID: CGDirectDisplayID) -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(atPath: stills.path)) ?? [])
            .filter { $0.hasPrefix("\(displayID)-") }
            .map { stills.appending(path: $0) }
    }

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

extension CGImage {
    func writePNG(to url: URL) throws {
        guard let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationAddImage(file, self, nil)
        guard CGImageDestinationFinalize(file) else { throw CocoaError(.fileWriteUnknown) }
    }
}
