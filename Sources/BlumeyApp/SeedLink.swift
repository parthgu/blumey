import Foundation

/// Links that carry a seed: a web address to share, and `blumey://` for the app.
enum SeedLink {
    /// Long enough for any phrase, short enough to survive a chat window.
    static let longest = 200

    /// The same `?seed=` that graditar.dev uses.
    static func web(_ seed: String) -> URL {
        var parts = URLComponents(string: "https://blumey.app/")!
        parts.queryItems = [URLQueryItem(name: "seed", value: seed)]
        // A plus sign is allowed in a query, but many servers read it as a space.
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return parts.url!
    }

    /// The seed in a link such as `blumey://open?seed=ada`. Any web page can send
    /// one of these, so it can do nothing except choose a seed.
    static func seed(in url: URL) -> String? {
        guard url.scheme?.lowercased() == "blumey",
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
            let seed = items.first(where: { $0.name == "seed" })?.value
        else { return nil }
        let line = seed.components(separatedBy: .newlines).joined(separator: " ")
        return line.isEmpty ? nil : String(line.prefix(longest))
    }
}
