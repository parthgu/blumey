import AppKit
import BlumeyShared
import GradientRenderer
import ScreenSaver

/// The screensaver: the same picture as the wallpaper, at the same moment, with
/// the seed in a corner.
///
/// The name in brackets is how macOS finds this class, through the bundle's
/// NSPrincipalClass.
@objc(BlumeySaverView)
public final class BlumeySaverView: ScreenSaverView {
    private var gradient: GradientView?
    private let caption = NSTextField(labelWithString: "")
    private var look = SharedLook()
    private var lookedAt = Date.distantPast

    /// Uptime when it last began, and whether it has stopped drawing since.
    private var began = 0.0
    private(set) var isHeld = false
    // Tests replace these. The first two leave out time spent asleep.
    var uptime = { ProcessInfo.processInfo.systemUptime }
    var secondsSinceInput = {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
    }
    var isRealOneUp = {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        return session?["CGSSessionScreenIsLocked"] as? Bool == true
            || !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.ScreenSaver.Engine").isEmpty
    }

    public override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        wantsLayer = true
        layer?.backgroundColor = .black

        // macOS often forgets to stop a screensaver. These messages are more
        // reliable, but only come when the real one ran: see `isForgotten`.
        let system = DistributedNotificationCenter.default()
        system.addObserver(
            self, selector: #selector(resume), name: Notification.Name("com.apple.screensaver.didstart"), object: nil,
            suspensionBehavior: .deliverImmediately)
        system.addObserver(
            self, selector: #selector(finish), name: Notification.Name("com.apple.screensaver.willstop"), object: nil,
            suspensionBehavior: .deliverImmediately)
        system.addObserver(
            self, selector: #selector(finish), name: Notification.Name("com.apple.screensaver.didstop"), object: nil,
            suspensionBehavior: .deliverImmediately)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("BlumeySaverView is created in code") }

    public override func startAnimation() {
        super.startAnimation()
        begin()
    }

    public override func stopAnimation() {
        super.stopAnimation()
        finish()
    }

    /// Called by the screensaver's own timer.
    public override func animateOneFrame() {
        guard let gradient, !isHeld else { return }
        // Now and then is enough to catch midnight or a change in the app.
        if Date().timeIntervalSince(lookedAt) > 2 {
            if isForgotten { return hold() }
            readLook()
        }
        gradient.drawFrame()
    }

    /// Opening the screensaver settings makes macOS start the chosen one at full
    /// size behind the scenes, and leave it running for hours. Its window looks the
    /// same from in here as the real one's, so go by what is happening on the Mac.
    /// The real one goes away at the first touch, or stays up while it is locked.
    private var isForgotten: Bool { uptime() - secondsSinceInput() > began + 30 && !isRealOneUp() }

    /// Stops drawing and keeps the last picture, in case it is in a preview.
    private func hold() {
        isHeld = true
        animationTimeInterval = 60
    }

    @objc private func resume() {
        began = uptime()
        guard isHeld else { return }
        isHeld = false
        readLook()
    }

    private func begin() {
        resume()
        guard gradient == nil, let renderer = try? GradientRenderer() else { return }
        let view = GradientView(seed: SharedLook.load().seed, renderer: renderer)
        view.isDrivenByHand = true
        view.frame = bounds
        view.autoresizingMask = [.width, .height]
        addSubview(view)
        gradient = view
        // The small preview in System Settings has no room for words.
        if bounds.width > 500 { addCaption() }
        readLook()
        view.drawFrame()
    }

    /// Lets go of everything, so that a forgotten screensaver costs nothing.
    @objc private func finish() {
        gradient?.removeFromSuperview()
        gradient = nil
        caption.removeFromSuperview()
    }

    private func readLook() {
        lookedAt = Date()
        look = SharedLook.load()
        gradient?.clockOffset = look.clockOffset
        gradient?.tuning = look.tuning
        gradient?.seed = look.seed
        caption.stringValue = look.seed
        animationTimeInterval = 1 / Double(max(1, min(60, look.frameRate)))
    }

    /// For tests: makes the next frame look again.
    func forgetLook() { lookedAt = .distantPast }

    private func addCaption() {
        caption.font = .systemFont(ofSize: 13, weight: .medium)
        caption.textColor = NSColor(white: 1, alpha: 0.85)
        caption.lineBreakMode = .byTruncatingTail
        // Colours pass behind it, so it brings its own contrast.
        let shadow = NSShadow()
        shadow.shadowColor = NSColor(white: 0, alpha: 0.45)
        shadow.shadowBlurRadius = 5
        caption.wantsLayer = true
        caption.shadow = shadow
        caption.translatesAutoresizingMaskIntoConstraints = false
        addSubview(caption)
        NSLayoutConstraint.activate([
            caption.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 28),
            caption.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -24),
            caption.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, multiplier: 0.4),
        ])
    }

    public override var hasConfigureSheet: Bool { false }
}
