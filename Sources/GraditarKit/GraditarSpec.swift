import Foundation

/// The graditar version this port reproduces.
public let graditarAlgorithmVersion = 1

/// A pinned trait: a fixed value, or a list the seed picks one from.
public enum TraitPin: Sendable, Equatable {
    case value(Double)
    case choices([Double])
}

public enum Trait: String, CaseIterable, Sendable {
    // The order matters: a trait's position is its index in the seed's stream.
    case hue, harmony, tone, spots, spread, softness, highlight, layout
}

public struct Spot: Sendable, Equatable {
    /// Centre and radii, as percentages of the frame.
    public var x, y, rx, ry: Double
    public var color: RGB8
}

public struct Highlight: Sendable, Equatable {
    public var x, y, rx, ry, opacity: Double
}

/// A seed resolved into colours and shapes. A port of graditar's `graditarSpec`.
public struct GraditarSpec: Sendable {
    public let traits: [Trait: Double]
    public let colors: [RGB8]
    public let spots: [Spot]
    public let falloff: [Double]
    public let highlight: Highlight?

    /// The colour behind everything, always the first of the palette.
    public var base: RGB8 { colors[0] }

    public subscript(trait: Trait) -> Double { traits[trait]! }

    /// Hue offsets in degrees, ordered from neighbouring colours to opposites.
    static let harmonies: [[Double]] = [
        [0, 24, 48, -20],
        [0, 35, 70, -35],
        [0, -45, 45, 90],
        [0, 60, 120, -40],
        [0, 150, 210, 30],
        [0, 120, 240],
        [0, 180, 28, 208],
    ]

    public init(seed: String, pins: [Trait: TraitPin] = [:]) {
        let stream = SeedStream(seed: seed)
        var traits: [Trait: Double] = [:]
        for (i, trait) in Trait.allCases.enumerated() {
            traits[trait] = Self.pick(pins[trait], stream.unit(i))
        }
        if pins[.spots] == nil {
            // Left to the seed, there are always at least three spots out of nine.
            traits[.spots] = 0.25 + 0.75 * traits[.spots]!
        }
        self.traits = traits

        let tone = traits[.tone]!, softness = traits[.softness]!
        let harmony = Int(traits[.harmony]! * Double(Self.harmonies.count))
        let offsets = Self.harmonies[min(Self.harmonies.count - 1, harmony)]
        let lightness = 0.8 - 0.14 * tone
        let chroma = 0.15 + 0.12 * tone
        let colors = offsets.enumerated().map { i, offset -> RGB8 in
            let turn = (traits[.hue]! * 360 + offset).truncatingRemainder(dividingBy: 360)
            let hue = (turn + 360).truncatingRemainder(dividingBy: 360)
            // Yellows and greens look clean when light, blues when darker.
            let toward = cos((hue - 105) * .pi / 180)
            let lean = toward * (toward > 0 ? 0.18 : 0.08)
            let jitter = (stream.unit(16 + i) - 0.5) * 0.08
            return Self.hex(
                l: min(0.9, lightness + lean + jitter),
                c: chroma * (0.85 + 0.3 * stream.unit(24 + i)),
                h: hue)
        }
        self.colors = colors

        let layout = UInt32(Int(traits[.layout]! * 65535) + 1)
        let g = SeedStream(hash: SeedStream.mix(stream.hash ^ (layout &* 0x85eb_ca6b)))
        let count = 1 + Int(jsRound(traits[.spots]! * 8))
        let reach = 24 + 26 * traits[.spread]!
        let grow = 0.95 + 0.25 * softness
        let spots = (0..<count).map { i -> Spot in
            let n = 8 * i
            let angle = g.unit(n) * .pi * 2
            let dist = (0.35 + 0.65 * g.unit(n + 1).squareRoot()) * reach
            let r = (34 + 34 * g.unit(n + 2)) * grow
            let squash = 0.82 + 0.36 * g.unit(n + 3)
            return Spot(
                x: Self.tenth(50 + cos(angle) * dist + (g.unit(n + 4) - 0.5) * 20),
                y: Self.tenth(50 + sin(angle) * dist + (g.unit(n + 5) - 0.5) * 20),
                rx: Self.tenth(r * squash),
                ry: Self.tenth(r / squash),
                color: colors[i % colors.count])
        }
        // JavaScript's sort keeps ties in order. Swift does not promise that, so
        // the original position breaks ties.
        self.spots = spots.enumerated().sorted {
            let (p, q) = ($0.element.rx * $0.element.ry, $1.element.rx * $1.element.ry)
            return p == q ? $0.offset < $1.offset : p > q
        }.map(\.element)

        let power = 0.65 + 0.75 * softness
        falloff = (0...8).map { i in
            jsRound(pow(0.5 + 0.5 * cos(.pi * Double(i) / 8), power) * 100) / 100
        }

        let glow = traits[.highlight]!
        highlight = glow > 0
            ? Highlight(
                x: Self.tenth(26 + 18 * g.unit(900)), y: Self.tenth(22 + 18 * g.unit(901)),
                rx: 34, ry: 34, opacity: jsRound(glow * 40) / 100)
            : nil
    }

    private static func pick(_ pin: TraitPin?, _ u: Double) -> Double {
        switch pin {
        case .value(let v): return min(1, max(0, v))
        case .choices(let list) where !list.isEmpty:
            return min(1, max(0, list[Int(u * Double(list.count))]))
        default: return u
        }
    }

    private static func tenth(_ v: Double) -> Double { jsRound(v * 10) / 10 }

    /// graditar searches on chroma itself, so this repeats that search exactly
    /// instead of using `OKLab.encodedSRGB`.
    private static func hex(l: Double, c: Double, h: Double) -> RGB8 {
        var color = OKLab(l: l, chroma: c, hueDegrees: h)
        if !color.isInGamut {
            var lo = 0.0, hi = c
            for _ in 0..<12 {
                let mid = (lo + hi) / 2
                if OKLab(l: l, chroma: mid, hueDegrees: h).isInGamut { lo = mid } else { hi = mid }
            }
            color = OKLab(l: l, chroma: lo, hueDegrees: h)
        }
        let v = color.linear.map { UInt8(jsRound(encodeSRGB($0) * 255)) }
        return RGB8(r: v[0], g: v[1], b: v[2])
    }
}
