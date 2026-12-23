import Metal
import QuartzCore

/// One surface's drawing state: its low-resolution colour field and, while a
/// crossfade runs, the picture it is fading away from. Each display has its own.
final class Canvas {
    /// Longest side of the low-resolution pass.
    static let fieldSize = 640

    private var current: MTLTexture?
    private var previous: MTLTexture?
    private var fadeStart = 0.0
    private var fadeLength = 0.0

    var isFading: Bool { previous != nil }

    /// Fades from whatever is on screen now to whatever is drawn next. Starting
    /// again halfway through is fine, because the field already holds the mix.
    func beginFade(seconds: Double, now: Double = CACurrentMediaTime()) {
        guard let current else { return }
        previous = current
        self.current = nil
        fadeStart = now
        fadeLength = seconds
    }

    /// The outgoing picture and how strongly it still shows, from 1 to 0.
    func outgoing(now: Double = CACurrentMediaTime()) -> (MTLTexture, Float)? {
        guard let previous else { return nil }
        let strength = 1 - smoothstep(0, fadeLength, now - fadeStart)
        if strength <= 0 {
            self.previous = nil
            return nil
        }
        return (previous, Float(strength))
    }

    func texture(for target: MTLTexture, device: MTLDevice) -> MTLTexture? {
        let scale = min(1, Double(Self.fieldSize) / Double(max(target.width, target.height)))
        // Steps of 16 avoid a new texture for every pixel of a window resize.
        func side(_ v: Int) -> Int { max(16, Int((Double(v) * scale / 16).rounded(.up)) * 16) }
        let (w, h) = (side(target.width), side(target.height))
        if let current, current.width == w, current.height == h { return current }
        let d = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba16Float, width: w, height: h, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .private
        current = device.makeTexture(descriptor: d)
        return current
    }
}
