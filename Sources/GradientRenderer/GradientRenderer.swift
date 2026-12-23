import CoreGraphics
import Foundation
import GraditarKit
import Metal

/// A seed prepared for drawing: its colours as a small texture, and its motion.
public struct GradientScene {
    public let seed: String
    let tone: Double
    public let spec: GraditarSpec
    let flow: Flow
    let palette: MTLTexture
}

public enum RendererError: Error {
    case noGPU
    case outOfMemory
}

/// Draws a scene in two passes: the soft colour field at low resolution, then a
/// smooth enlargement with grain at full resolution.
public final class GradientRenderer {
    public let device: MTLDevice
    let queue: MTLCommandQueue
    private let fieldPipeline: MTLRenderPipelineState
    private let fadePipeline: MTLRenderPipelineState
    private let finishPipeline: MTLRenderPipelineState
    private var recent: GradientScene?

    public static let pixelFormat = MTLPixelFormat.bgra8Unorm
    public static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    public init() throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
            throw RendererError.noGPU
        }
        self.device = device
        self.queue = queue
        let library = try device.makeLibrary(source: shaderSource, options: nil)
        func pipeline(_ name: String, _ format: MTLPixelFormat) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = library.makeFunction(name: "fullscreen")
            d.fragmentFunction = library.makeFunction(name: name)
            d.colorAttachments[0].pixelFormat = format
            if name == "fade" {
                d.colorAttachments[0].isBlendingEnabled = true
                d.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
                d.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
            }
            return try device.makeRenderPipelineState(descriptor: d)
        }
        fieldPipeline = try pipeline("field", .rgba16Float)
        fadePipeline = try pipeline("fade", .rgba16Float)
        finishPipeline = try pipeline("finish", Self.pixelFormat)
    }

    /// `tone` moves graditar's own tone trait, so every result is still a palette
    /// graditar can make from this seed.
    public func makeScene(seed: String, tone: Double = 0) throws -> GradientScene {
        // Every display and the panel's preview ask for the same one.
        if let recent, recent.seed == seed, recent.tone == tone { return recent }
        let original = GraditarSpec(seed: seed)
        var spec = original
        if tone != 0 {
            let own = original[.tone]
            spec = GraditarSpec(seed: seed, pins: [.tone: .value(own + (tone > 0 ? 1 - own : own) * tone)])
        }
        let palette = Palette(spec, orderedLike: original)
        let (width, height) = (192, 33)
        let d = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba16Unorm, width: width, height: height, mipmapped: false)
        d.usage = .shaderRead
        guard let texture = device.makeTexture(descriptor: d) else { throw RendererError.outOfMemory }
        var pixels: [UInt16] = []
        pixels.reserveCapacity(width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let color = palette.color(
                    position: Double(x) / Double(width - 1),
                    shade: Double(y) / Double(height - 1) * 2 - 1)
                pixels += color.encodedSRGB.map { UInt16(($0 * 65535).rounded()) }
                pixels.append(65535)
            }
        }
        texture.replace(
            region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0,
            withBytes: pixels, bytesPerRow: width * 8)
        let scene = GradientScene(
            seed: seed, tone: tone, spec: spec, flow: Flow(seed: seed, spec: spec, palette: palette),
            palette: texture)
        recent = scene
        return scene
    }

    /// Adds the drawing commands for one frame. `time` already includes speed.
    func encode(
        _ scene: GradientScene, time: Double, tuning: Tuning,
        on canvas: Canvas, into target: MTLTexture, _ buffer: MTLCommandBuffer
    ) {
        guard let small = canvas.texture(for: target, device: device) else { return }
        var uniforms = scene.flow.uniforms(
            time: time, width: target.width, height: target.height, tuning: tuning)

        func pass(to target: MTLTexture, draw: (MTLRenderCommandEncoder) -> Void) {
            let d = MTLRenderPassDescriptor()
            d.colorAttachments[0].texture = target
            d.colorAttachments[0].loadAction = .dontCare
            d.colorAttachments[0].storeAction = .store
            guard let encoder = buffer.makeRenderCommandEncoder(descriptor: d) else { return }
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
            draw(encoder)
            encoder.endEncoding()
        }
        func fill(_ encoder: MTLRenderCommandEncoder, _ pipeline: MTLRenderPipelineState, from source: MTLTexture) {
            encoder.setRenderPipelineState(pipeline)
            encoder.setFragmentTexture(source, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        }

        pass(to: small) { encoder in
            fill(encoder, fieldPipeline, from: scene.palette)
            if let (old, strength) = canvas.outgoing() {
                var strength = strength
                encoder.setFragmentBytes(&strength, length: MemoryLayout<Float>.size, index: 1)
                fill(encoder, fadePipeline, from: old)
            }
        }
        pass(to: target) { fill($0, finishPipeline, from: small) }
    }

    /// Draws one frame to an image.
    public func image(
        seed: String, time: Double, width: Int, height: Int, tuning: Tuning = Tuning()
    ) throws -> CGImage {
        try image(seed: seed, scaledTime: time * tuning.speed, width: width, height: height, tuning: tuning)
    }

    /// The same, for a time that already includes speed.
    func image(
        seed: String, scaledTime: Double, width: Int, height: Int, tuning: Tuning
    ) throws -> CGImage {
        let scene = try makeScene(seed: seed, tone: tuning.tone)
        let d = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: Self.pixelFormat, width: width, height: height, mipmapped: false)
        d.usage = .renderTarget
        d.storageMode = .shared
        guard let target = device.makeTexture(descriptor: d), let buffer = queue.makeCommandBuffer() else {
            throw RendererError.outOfMemory
        }
        encode(
            scene, time: scaledTime, tuning: tuning, on: Canvas(), into: target, buffer)
        buffer.commit()
        buffer.waitUntilCompleted()
        if let error = buffer.error { throw error }

        let rowBytes = width * 4
        var data = Data(count: rowBytes * height)
        data.withUnsafeMutableBytes {
            target.getBytes(
                $0.baseAddress!, bytesPerRow: rowBytes,
                from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        }
        let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue
        guard let provider = CGDataProvider(data: data as CFData),
            let image = CGImage(
                width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                bytesPerRow: rowBytes, space: Self.colorSpace, bitmapInfo: CGBitmapInfo(rawValue: info),
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { throw RendererError.outOfMemory }
        return image
    }
}
