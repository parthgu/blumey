import Foundation
import GraditarKit

/// A seed's colours, put in the order they sit next to each other on screen.
///
/// The picture works like a contour map: colour 1 only ever touches colour 2,
/// colour 2 touches 1 and 3, and so on. A good order keeps clashing hues apart.
struct Palette {
    let colors: [OKLab]
    /// How much of the picture each colour covers. Adds up to 1.
    let coverage: [Double]

    /// `spec` gives the colours, and `original` the order. They differ when the
    /// tone is adjusted, and the order must not jump while it is.
    init(_ spec: GraditarSpec, orderedLike original: GraditarSpec? = nil) {
        let labs = (original ?? spec).colors.map { OKLab($0) }
        var order = labs.indices.sorted { labs[$0].hueDegrees < labs[$1].hueDegrees }

        // Hues form a circle. Cut it at its widest gap, so the widest jump never
        // happens on screen. When two gaps are about as wide, cut the one that
        // would blend through olive, the least attractive mix.
        func cost(_ i: Int) -> Double {
            let from = labs[order[i]], to = labs[order[(i + 1) % order.count]]
            var gap = to.hueDegrees - from.hueDegrees
            if gap < 0 { gap += 360 }
            let middle = from.hueDegrees + gap / 2
            return gap + 12 * cos((middle - 115) * .pi / 180)
        }
        let cut = order.indices.max { cost($0) < cost($1) }!
        order = Array(order[(cut + 1)...] + order[...cut])

        colors = order.map { OKLab(spec.colors[$0]) }
        // graditar paints the first colour behind everything, so it leads here too.
        let weights = order.map { $0 == 0 ? 1.7 : 1.0 }
        let total = weights.reduce(0, +)
        coverage = weights.map { $0 / total }
    }

    /// Where one colour hands over to the next, from 0 to 1.
    var boundaries: [Double] {
        var sum = 0.0
        return coverage.dropLast().map {
            sum += $0
            return sum
        }
    }

    /// How quickly each pair hands over. Far-apart hues cross faster, because the
    /// colours halfway between them belong to neither and look out of place.
    var crispness: [Double] {
        zip(colors, colors.dropFirst()).map { 1 + 1.1 * smoothstep(70, 140, abs(Self.turn($0, $1))) }
    }

    /// Degrees around the hue circle from one colour to another, the short way.
    static func turn(_ from: OKLab, _ to: OKLab) -> Double {
        let d = to.hueDegrees - from.hueDegrees
        return d > 180 ? d - 360 : d < -180 ? d + 360 : d
    }

    /// The colour at `position` (0 is the first colour, 1 the last) and `shade`
    /// (-1 deep, 0 the exact palette colour, 1 light).
    func color(position: Double, shade: Double) -> OKLab {
        let x = min(1, max(0, position)) * Double(colors.count - 1)
        let i = min(colors.count - 2, Int(x))
        return Self.shaded(Self.blend(colors[i], colors[i + 1], x - Double(i)), shade)
    }

    /// Mixes in OKLab. Opposite hues would pass through grey, so the path bends
    /// around it: colour strength never falls far below that of the two ends.
    static func blend(_ from: OKLab, _ to: OKLab, _ t: Double) -> OKLab {
        var c = OKLab(
            l: from.l + (to.l - from.l) * t,
            a: from.a + (to.a - from.a) * t,
            b: from.b + (to.b - from.b) * t)
        let ends = from.chroma + (to.chroma - from.chroma) * t
        let turn = Self.turn(from, to)
        // Follow the hue circle for wide jumps, the straight line for near ones.
        let wide = smoothstep(60, 120, abs(turn))
        let arc = OKLab(l: c.l, chroma: ends * (1 - 0.35 * sin(.pi * t)), hueDegrees: from.hueDegrees + turn * t)
        c.a += (arc.a - c.a) * wide
        c.b += (arc.b - c.b) * wide
        return c
    }

    static func shaded(_ c: OKLab, _ shade: Double) -> OKLab {
        // Deep shades gain colour, light shades keep theirs, so neither turns
        // black or chalky.
        let deep = max(0, -shade), light = max(0, shade)
        // Darker yellow reads as olive and darker peach as sand. Real pigment
        // turns richer and redder instead, so warm colours do that here.
        let hue = c.hueDegrees
        let warm = smoothstep(45, 72, hue) * (1 - smoothstep(118, 140, hue))
        // Pale colours have room to gain strength. Without it they turn dusty.
        let pale = 1 - smoothstep(0.08, 0.2, c.chroma)
        return OKLab(
            l: c.l - deep * (0.085 - 0.04 * max(warm, pale)) + 0.06 * light * min(1, (1 - c.l) / 0.3),
            chroma: c.chroma * (1 + (0.10 + 0.25 * warm + 0.45 * pale) * deep - 0.06 * light),
            hueDegrees: hue - 14 * warm * deep)
    }
}

func smoothstep(_ a: Double, _ b: Double, _ x: Double) -> Double {
    let t = min(1, max(0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)
}
