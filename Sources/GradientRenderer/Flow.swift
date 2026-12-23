import Foundation
import GraditarKit
import simd

/// The user's adjustments. 1 means "what the seed asked for".
public struct Tuning: Sendable, Equatable, Codable {
    public var speed = 1.0
    public var flow = 1.0
    public var softness = 1.0
    public var grain = 1.0
    /// -1 is the palest the seed can be, 0 its own tone, 1 the most vivid.
    public var tone = 0.0

    /// The largest change grain makes to a colour value, from 0 to 1.
    var grainStrength: Double { 0.022 * grain }

    public init(
        speed: Double = 1, flow: Double = 1, softness: Double = 1, grain: Double = 1, tone: Double = 0
    ) {
        self.speed = speed
        self.flow = flow
        self.softness = softness
        self.grain = grain
        self.tone = tone
    }
}

/// Matches `Uniforms` in Shader.swift, field for field.
struct Uniforms {
    var stretch = simd_float2x2(1)
    var boundaries = SIMD4<Float>(repeating: 9)
    var crispness = SIMD4<Float>(repeating: 1)
    /// One noise layer each: x and y offset, time, and the whole-number cell.
    var layers: (Layer, Layer, Layer, Layer, Layer, Layer, Layer) = (
        Layer(), Layer(), Layer(), Layer(), Layer(), Layer(), Layer())
    var extent = SIMD2<Float>(1, 1)
    var tilt = SIMD2<Float>(0, 0)
    var bands: Float = 3
    var flow: Float = 1
    var softness: Float = 1
    var grain: Float = 0

    struct Layer {
        var fraction = SIMD4<Float>()
        var cell = SIMD4<Int32>()
    }
}

/// How one seed moves. Everything that depends on time is worked out here in
/// double precision and handed to the GPU as small numbers.
public struct Flow: Sendable {
    /// The noise repeats every 256 cells, so time can wrap there with no visible
    /// jump. Each layer runs at its own rate, so the picture as a whole does not
    /// repeat in any useful sense.
    static let period = 256.0

    let origins: [SIMD3<Double>]
    let drifts: [SIMD2<Double>]
    let stretchAngle: Double
    let tiltAngle: Double
    let seedSpeed: Double
    let seedFlow: Double
    let seedSoftness: Double
    let zoom: Double
    let boundaries: [Double]
    let crispness: [Double]

    /// Cells per second along the time axis.
    static let rates = [0.047, 0.041, 0.059, 0.053, 0.031, 0.037, 0.029]

    init(seed: String, spec: GraditarSpec, palette: Palette) {
        // graditar uses indices below 40 of this stream for colour.
        let stream = SeedStream(seed: seed)
        // graditar's layout trait rearranges shapes without touching colours.
        let shift = spec[.layout] * 97
        origins = (0..<7).map { i in
            SIMD3(
                stream.unit(48 + 5 * i) * Self.period + shift,
                stream.unit(49 + 5 * i) * Self.period,
                stream.unit(50 + 5 * i) * Self.period)
        }
        drifts = (0..<7).map { i in
            let angle = stream.unit(51 + 5 * i) * 2 * .pi
            return SIMD2(cos(angle), sin(angle)) * (0.008 + 0.012 * stream.unit(52 + 5 * i))
        }
        stretchAngle = stream.unit(40) * .pi
        tiltAngle = stream.unit(41) * 2 * .pi
        seedSpeed = 0.85 + 0.3 * stream.unit(42)
        seedFlow = 0.85 + 0.3 * stream.unit(43)
        seedSoftness = 0.75 + 0.5 * spec[.softness]
        // More spots, slightly smaller fields. Always a few large ones.
        zoom = 1.12 + 0.24 * (spec[.spots] - 0.25) / 0.75 + 0.1 * (spec[.spread] - 0.5)
        boundaries = palette.boundaries
        crispness = palette.crispness
    }

    /// `time` is in seconds, normally since 1970, already scaled by the speed
    /// slider.
    func uniforms(time: Double, width: Int, height: Int, tuning: Tuning) -> Uniforms {
        let t = time * seedSpeed
        var u = Uniforms()

        // Keep the amount of picture constant whatever the window's shape.
        let w = Double(max(1, width)), h = Double(max(1, height))
        let side = (w * h).squareRoot()
        u.extent = SIMD2(Float(w / side * zoom), Float(h / side * zoom))

        // Squeezing one direction turns round blobs into long tongues.
        let angle = stretchAngle + t.wrapped(at: 1400) / 1400 * 2 * .pi
        let c = cos(angle), s = sin(angle)
        let (long, short) = (0.55, 1.35)
        u.stretch = simd_float2x2(
            SIMD2(Float(long * c * c + short * s * s), Float((long - short) * c * s)),
            SIMD2(Float((long - short) * c * s), Float(long * s * s + short * c * c)))

        // A slow, faint slope across the picture, so several colours always show.
        let lean = tiltAngle - t.wrapped(at: 620) / 620 * 2 * .pi
        u.tilt = SIMD2(Float(cos(lean)), Float(sin(lean)))

        withUnsafeMutableBytes(of: &u.layers) { raw in
            let layers = raw.bindMemory(to: Uniforms.Layer.self)
            for i in 0..<7 {
                let o = origins[i], d = drifts[i]
                let p = SIMD3(o.x + d.x * t, o.y + d.y * t, o.z + Self.rates[i] * t)
                for axis in 0..<3 {
                    let v = p[axis].wrapped(at: Self.period)
                    layers[i].cell[axis] = Int32(v.rounded(.down))
                    layers[i].fraction[axis] = Float(v - v.rounded(.down))
                }
            }
        }

        for (i, b) in boundaries.enumerated() { u.boundaries[i] = Float(b) }
        for (i, c) in crispness.enumerated() { u.crispness[i] = Float(c) }
        u.bands = Float(boundaries.count)
        u.flow = Float(seedFlow * tuning.flow)
        u.softness = Float(seedSoftness * tuning.softness)
        u.grain = Float(tuning.grainStrength)
        return u
    }
}

extension Double {
    /// The remainder from 0 up to `period`, also for negative numbers.
    func wrapped(at period: Double) -> Double {
        let r = truncatingRemainder(dividingBy: period)
        return r < 0 ? r + period : r
    }
}
