import Foundation
import GradientRenderer
import ImageIO
import Metal
import UniformTypeIdentifiers

// Draws the picture layers of the app icon into Design/Blumey.icon. The gradient
// is a real one: seed "pinstripe", at a moment with a good fold in it.
let seed = "pinstripe"
let moment = 1_766_000_450.0
let size = 1024
let pathsPerPixel = 4096

/// Matches `Shot` in Studio.swift, field for field.
struct Shot {
    var size = Int32(1024), paths = Int32(8), pass = Int32(0), dark = Int32(0), beadOnly = Int32(0)
}

/// The same numbers every time, so drawing the icon again gives the same files.
struct Steady: RandomNumberGenerator {
    private var state: UInt64 = 1984

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

func save(_ image: CGImage, to url: URL) throws {
    guard let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw CocoaError(.fileWriteUnknown)
    }
    CGImageDestinationAddImage(file, image, nil)
    guard CGImageDestinationFinalize(file) else { throw CocoaError(.fileWriteUnknown) }
}

/// Stored as sRGB, so the GPU reads real amounts of light from it.
@MainActor func texture(of image: CGImage) -> MTLTexture {
    let row = image.width * 4
    var bytes = [UInt8](repeating: 0, count: row * image.height)
    bytes.withUnsafeMutableBytes {
        CGContext(
            data: $0.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: row,
            space: GradientRenderer.colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
            .draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    let kind = MTLTextureDescriptor.texture2DDescriptor(
        pixelFormat: .rgba8Unorm_srgb, width: image.width, height: image.height, mipmapped: false)
    let texture = device.makeTexture(descriptor: kind)!
    texture.replace(
        region: MTLRegionMake2D(0, 0, image.width, image.height), mipmapLevel: 0, withBytes: bytes, bytesPerRow: row)
    return texture
}

let folder = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "Design/Blumey.icon/Assets")
let renderer = try GradientRenderer()
var calm = Tuning()
calm.grain = 0
let gradient = try renderer.image(seed: seed, time: moment, width: size, height: size, tuning: calm)

let device = renderer.device
let picture = texture(of: gradient)
let queue = device.makeCommandQueue()!
let library = try device.makeLibrary(source: studioSource, options: nil)
let pipeline = try device.makeComputePipelineState(function: library.makeFunction(name: "draw")!)

@MainActor func draw(dark: Bool, beadOnly: Bool) -> CGImage {
    let sums = device.makeBuffer(length: size * size * 16, options: .storageModeShared)!
    var shot = Shot(size: Int32(size), dark: dark ? 1 : 0, beadOnly: beadOnly ? 1 : 0)
    // Many short passes, so the Mac stays usable while this runs.
    for pass in 0..<(pathsPerPixel / Int(shot.paths)) {
        shot.pass = Int32(pass)
        let commands = queue.makeCommandBuffer()!
        let encoder = commands.makeComputeCommandEncoder()!
        encoder.setComputePipelineState(pipeline)
        encoder.setTexture(picture, index: 0)
        encoder.setBuffer(sums, offset: 0, index: 0)
        encoder.setBytes(&shot, length: MemoryLayout<Shot>.stride, index: 1)
        encoder.dispatchThreads(
            MTLSize(width: size, height: size, depth: 1),
            threadsPerThreadgroup: MTLSize(width: 16, height: 16, depth: 1))
        encoder.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
    }

    let values = sums.contents().bindMemory(to: SIMD4<Float>.self, capacity: size * size)
    var random = Steady()
    var bytes = [UInt8](repeating: 0, count: size * size * 4)
    for i in 0..<(size * size) where values[i].w > 0 {
        let alpha = values[i].w / Float(pathsPerPixel)
        for channel in 0..<3 {
            var light = values[i][channel] / values[i].w
            if light > 0.8 { light = 0.8 + 0.2 * (1 - exp(-(light - 0.8) / 0.2)) }  // highlights ease into white
            let encoded = light <= 0.003_130_8 ? 12.92 * light : 1.055 * pow(light, 1 / 2.4) - 0.055
            // A random fraction hides banding.
            bytes[i * 4 + channel] = UInt8(min(255, encoded * alpha * 255 + Float.random(in: 0..<1, using: &random)))
        }
        bytes[i * 4 + 3] = UInt8((alpha * 255).rounded())
        for channel in 0..<3 { bytes[i * 4 + channel] = min(bytes[i * 4 + channel], bytes[i * 4 + 3]) }
    }
    return bytes.withUnsafeMutableBytes {
        CGContext(
            data: $0.baseAddress, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
            space: GradientRenderer.colorSpace,
            bitmapInfo: (beadOnly ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue)!.makeImage()!
    }
}

try save(draw(dark: false, beadOnly: true), to: folder.appendingPathComponent("bead.png"))
try save(draw(dark: false, beadOnly: false), to: folder.appendingPathComponent("plate-light.png"))
try save(draw(dark: true, beadOnly: false), to: folder.appendingPathComponent("plate-dark.png"))
