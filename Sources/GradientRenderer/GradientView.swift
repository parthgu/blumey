import AppKit
import Metal
import QuartzCore

/// An AppKit view filled with a moving gradient.
///
/// It draws straight into a Metal layer, driven by the display's own refresh
/// signal, so frames land exactly when the screen is ready for them. When nobody
/// can see it, or it is paused, that signal is switched off and it costs nothing.
public final class GradientView: NSView {
    private let renderer: GradientRenderer
    private let canvas = Canvas()
    private let metalLayer = CAMetalLayer()
    private let grainLayer = GrainLayer()
    private var scene: GradientScene?
    private var link: CADisplayLink?
    private var stats: FrameStats?

    /// The point in the seed's motion drawn last. While paused, it stays here.
    private var lastTime: Double?
    private var needsFrame = true

    public var seed: String {
        didSet {
            guard seed != oldValue else { return }
            canvas.beginFade(seconds: 0.6)
            loadScene()
            redraw()
        }
    }

    public var tuning = Tuning() {
        didSet {
            guard tuning != oldValue else { return }
            if tuning.tone != oldValue.tone { loadScene() }
            updateGrain()
            redraw()
        }
    }

    /// Added to the wall clock, so that changing the speed doesn't move the
    /// picture. Every display must get the same value to show the same picture.
    public var clockOffset = 0.0

    /// While paused, the last frame stays on screen. Resuming fades to where the
    /// shared clock is by then.
    public var isPaused = false {
        didSet {
            if isPaused != oldValue { updateLink() }
        }
    }

    /// Set this to draw only when `drawFrame` is called. Screensavers need it: they
    /// run in a window that macOS shows on their behalf, where the usual signals
    /// about the display and being visible can't be relied on.
    public var isDrivenByHand = false {
        didSet { updateLink() }
    }

    public func drawFrame() { draw(inStepWithWindow: false) }

    /// 60 is plenty for slow motion, even on a 120 Hz screen. 30 halves the CPU
    /// and GPU work, and only fast, tight edges look any different.
    public var frameRate = 60 {
        didSet { if frameRate != oldValue { updateFrameRate() } }
    }

    private var currentTime: Double {
        if isPaused, let lastTime { return lastTime }
        return Date().timeIntervalSince1970 * tuning.speed + clockOffset
    }

    public init(seed: String, renderer: GradientRenderer) {
        self.seed = seed
        self.renderer = renderer
        super.init(frame: .zero)
        metalLayer.device = renderer.device
        metalLayer.pixelFormat = GradientRenderer.pixelFormat
        metalLayer.colorspace = GradientRenderer.colorSpace
        metalLayer.framebufferOnly = true
        metalLayer.isOpaque = true
        metalLayer.addSublayer(grainLayer)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        if ProcessInfo.processInfo.environment["BLUMEY_STATS"] != nil { stats = FrameStats() }
        loadScene()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("GradientView is created in code") }

    public override func makeBackingLayer() -> CALayer { metalLayer }

    private func loadScene() {
        // On failure the previous scene stays on screen.
        if let next = try? renderer.makeScene(seed: seed, tone: tuning.tone) { scene = next }
    }

    // MARK: When to draw

    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        link?.invalidate()
        link = nil
        NotificationCenter.default.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        guard let window else { return }
        NotificationCenter.default.addObserver(
            self, selector: #selector(updateLink),
            name: NSWindow.didChangeOcclusionStateNotification, object: window)
        let link = displayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
        updateFrameRate()
        resizeLayer()
        updateLink()
    }

    @objc private func updateLink() {
        let isVisible = window?.occlusionState.contains(.visible) == true
        link?.isPaused = isDrivenByHand || !(isVisible && (!isPaused || needsFrame || canvas.isFading))
    }

    private func updateFrameRate() {
        let rate = Float(frameRate)
        link?.preferredFrameRateRange = CAFrameRateRange(minimum: rate / 2, maximum: rate, preferred: rate)
    }

    private func redraw() {
        needsFrame = true
        updateLink()
    }

    // MARK: Size

    public override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        resizeLayer()
    }

    public override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        resizeLayer()
        // While the window is being dragged, draw in step with it. Otherwise the
        // old frame is stretched for a moment and the edges wobble.
        if inLiveResize { draw(inStepWithWindow: true) }
    }

    private func resizeLayer() {
        // One pixel per point, which is half resolution on a Retina screen. See
        // GrainLayer for why.
        metalLayer.contentsScale = 1
        grainLayer.frame = metalLayer.bounds
        updateGrain()
        let size = CGSize(width: bounds.width.rounded(), height: bounds.height.rounded())
        if size.width > 0, size.height > 0, size != metalLayer.drawableSize {
            metalLayer.drawableSize = size
            redraw()
        }
    }

    private func updateGrain() {
        grainLayer.update(strength: tuning.grainStrength, scale: Double(window?.backingScaleFactor ?? 2))
    }

    // MARK: Drawing

    /// The picture on screen right now, drawn again at any size.
    public func currentFrame(width: Int, height: Int) throws -> CGImage {
        try renderer.image(
            seed: seed, scaledTime: currentTime, width: width, height: height, tuning: tuning)
    }

    @objc private func tick() {
        draw(inStepWithWindow: inLiveResize)
        updateLink()
    }

    private func draw(inStepWithWindow: Bool) {
        metalLayer.presentsWithTransaction = inStepWithWindow
        guard bounds.width > 0, bounds.height > 0, let scene,
            let drawable = metalLayer.nextDrawable(),
            let buffer = renderer.queue.makeCommandBuffer()
        else { return }

        let time = currentTime
        // After any gap, such as a pause or a covered screen, the clock has moved
        // on. Fade there instead of cutting.
        if let lastTime, abs(time - lastTime) > 0.5, !canvas.isFading { canvas.beginFade(seconds: 1.2) }
        lastTime = time
        needsFrame = false

        var tuning = tuning
        tuning.grain = 0  // GrainLayer adds it.
        renderer.encode(
            scene, time: time, tuning: tuning,
            on: canvas, into: drawable.texture, buffer)
        stats?.watch(buffer)
        if inStepWithWindow {
            buffer.commit()
            buffer.waitUntilScheduled()
            drawable.present()
        } else {
            buffer.present(drawable)
            buffer.commit()
        }
    }
}

/// Prints frame rate, CPU and GPU use every five seconds. Turned on by setting
/// the BLUMEY_STATS environment variable.
private final class FrameStats: @unchecked Sendable {
    private let lock = NSLock()
    private var frames = 0
    private var gpuSeconds = 0.0
    private var start = CACurrentMediaTime()
    private var cpuStart = FrameStats.cpuSeconds()

    func watch(_ buffer: MTLCommandBuffer) {
        buffer.addCompletedHandler { [self] buffer in
            lock.withLock {
                frames += 1
                gpuSeconds += buffer.gpuEndTime - buffer.gpuStartTime
                let now = CACurrentMediaTime(), span = now - start
                guard span >= 5 else { return }
                let cpu = Self.cpuSeconds()
                print(
                    String(
                        format: "%.1f fps  CPU %.1f%% of one core  GPU busy %.1f%% (%.2f ms a frame)",
                        Double(frames) / span, (cpu - cpuStart) / span * 100,
                        gpuSeconds / span * 100, gpuSeconds / Double(frames) * 1000))
                fflush(stdout)
                (frames, gpuSeconds, start, cpuStart) = (0, 0, now, cpu)
            }
        }
    }

    private static func cpuSeconds() -> Double {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        func seconds(_ t: timeval) -> Double { Double(t.tv_sec) + Double(t.tv_usec) / 1e6 }
        return seconds(usage.ru_utime) + seconds(usage.ru_stime)
    }
}
