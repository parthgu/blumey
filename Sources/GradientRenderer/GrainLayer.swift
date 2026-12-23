import AppKit
import QuartzCore

/// Fine grain at full resolution, laid over the gradient.
///
/// The gradient is soft, so it is drawn at half resolution on a Retina screen and
/// enlarged. Grain has to stay sharp, but it never moves, so it is one small tile
/// that the system repeats. That saves three full-screen frame buffers, about
/// 130 MB on a 5K display.
final class GrainLayer: CALayer {
    private static let side = 512
    private var strength = -1.0
    private var tileScale = 0.0

    override init() {
        super.init()
        // No implicit fades when the layer is resized or changed.
        actions = ["bounds": NSNull(), "position": NSNull(), "backgroundColor": NSNull(), "contents": NSNull()]
    }

    override init(layer: Any) { super.init(layer: layer) }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("GrainLayer is created in code") }

    /// `strength` is the largest change to a colour value, from 0 to 1.
    func update(strength: Double, scale: Double) {
        guard strength != self.strength || scale != tileScale else { return }
        self.strength = strength
        tileScale = scale
        guard strength > 0, let tile = Self.tile(strength: strength) else {
            backgroundColor = nil
            return
        }
        let points = Double(Self.side) / scale
        let image = NSImage(cgImage: tile, size: NSSize(width: points, height: points))
        backgroundColor = NSColor(patternImage: image).cgColor
    }

    /// White or black pixels at a faint opacity: white lightens, black darkens.
    static func tile(strength: Double) -> CGImage? {
        var random = RepeatableRandom(state: 0x9e37_79b9_7f4a_7c15)
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        for i in 0..<(side * side) {
            // Two uniform values make a triangular spread, as in the shader.
            let noise = random.unit() + random.unit() - 1
            // White moves a colour by (1 - c), black by c: half as far as adding
            // the noise would, on average. Doubling makes up for it. The random
            // remainder keeps faint grain from rounding away to nothing.
            let alpha = UInt8(min(255, abs(noise) * strength * 2 * 255 + random.unit()))
            let value = noise > 0 ? alpha : 0
            (pixels[4 * i], pixels[4 * i + 1], pixels[4 * i + 2], pixels[4 * i + 3]) = (value, value, value, alpha)
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(
            width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4,
            space: GradientRenderer.colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

/// A small repeatable generator, so the grain is the same on every launch.
private struct RepeatableRandom {
    var state: UInt64

    mutating func unit() -> Double {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return Double(state >> 11) / Double(1 << 53)
    }
}
