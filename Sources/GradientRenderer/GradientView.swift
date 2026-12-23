import AppKit
import Metal
import QuartzCore

/// An AppKit view filled with a moving gradient.
///
/// It draws straight into a Metal layer, driven by the display's own refresh
/// signal, so frames land exactly when the screen is ready for them.
public final class GradientView: NSView {
    private let renderer: GradientRenderer
    private let metalLayer = CAMetalLayer()
    private var scene: Scene?
    private var link: CADisplayLink?
    private var stats: FrameStats?

    /// Added to the wall clock so a change of speed never makes the picture jump.
    private var clockOffset = 0.0

    public var seed: String {
        didSet { if seed != oldValue { loadScene() } }
    }

    public var tuning = Tuning() {
        didSet {
            guard tuning.speed != oldValue.speed else { return }
            let now = Date().timeIntervalSince1970
            clockOffset += now * (oldValue.speed - tuning.speed)
        }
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
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        if ProcessInfo.processInfo.environment["BLUMEY_STATS"] != nil { stats = FrameStats() }
        loadScene()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("GradientView is created in code") }

    public override func makeBackingLayer() -> CALayer { metalLayer }

    /// Goes back to the shared clock, so the picture matches every other Mac on
    /// the same seed again.
    public func resetClock() {
        clockOffset = 0
    }

    private func loadScene() {
        // On failure the previous scene stays on screen.
        if let next = try? renderer.makeScene(seed: seed) { scene = next }
    }

    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        link?.invalidate()
        link = nil
        guard window != nil else { return }
        let link = displayLink(target: self, selector: #selector(tick))
        // 60 is plenty for slow motion, and halves the work on 120 Hz screens.
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        self.link = link
        resizeLayer()
    }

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
        let scale = window?.backingScaleFactor ?? 2
        metalLayer.contentsScale = scale
        let size = CGSize(
            width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        if size.width > 0, size.height > 0, size != metalLayer.drawableSize {
            metalLayer.drawableSize = size
        }
    }

    @objc private func tick() {
        guard window?.occlusionState.contains(.visible) == true, !inLiveResize else {
            if inLiveResize { draw(inStepWithWindow: true) }
            return
        }
        draw(inStepWithWindow: false)
    }

    private func draw(inStepWithWindow: Bool) {
        metalLayer.presentsWithTransaction = inStepWithWindow
        guard bounds.width > 0, bounds.height > 0, let scene,
            let drawable = metalLayer.nextDrawable(),
            let buffer = renderer.queue.makeCommandBuffer()
        else { return }
        let time = Date().timeIntervalSince1970 * tuning.speed + clockOffset
        renderer.encode(scene, time: time, tuning: tuning, into: drawable.texture, buffer)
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
