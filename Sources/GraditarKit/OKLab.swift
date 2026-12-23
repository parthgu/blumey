import Foundation

/// A colour in OKLab, a space where equal distances look equally different.
public struct OKLab: Sendable, Equatable {
    public var l: Double
    public var a: Double
    public var b: Double

    public init(l: Double, a: Double, b: Double) {
        self.l = l
        self.a = a
        self.b = b
    }

    public init(l: Double, chroma: Double, hueDegrees: Double) {
        let h = hueDegrees * .pi / 180
        self.init(l: l, a: chroma * cos(h), b: chroma * sin(h))
    }

    public init(_ color: RGB8) {
        func linear(_ v: UInt8) -> Double {
            let s = Double(v) / 255
            return s <= 0.04045 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4)
        }
        let r = linear(color.r), g = linear(color.g), b = linear(color.b)
        let l_ = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m_ = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s_ = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        self.init(
            l: 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
            a: 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
            b: 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_)
    }

    public var chroma: Double { (a * a + b * b).squareRoot() }

    public var hueDegrees: Double {
        let h = atan2(b, a) * 180 / .pi
        return h < 0 ? h + 360 : h
    }

    /// Linear-light sRGB, which can fall outside 0 to 1.
    var linear: [Double] {
        let l_ = pow(l + 0.3963377774 * a + 0.2158037573 * b, 3)
        let m_ = pow(l - 0.1055613458 * a - 0.0638541728 * b, 3)
        let s_ = pow(l - 0.0894841775 * a - 1.291485548 * b, 3)
        return [
            4.0767416621 * l_ - 3.3077115913 * m_ + 0.2309699292 * s_,
            -1.2684380046 * l_ + 2.6097574011 * m_ - 0.3413193965 * s_,
            -0.0041960863 * l_ - 0.7034186147 * m_ + 1.707614701 * s_,
        ]
    }

    var isInGamut: Bool { linear.allSatisfy { $0 >= -0.0005 && $0 <= 1.0005 } }

    /// Gamma-encoded sRGB from 0 to 1. Chroma is reduced until the colour fits.
    public var encodedSRGB: [Double] {
        var fitted = self
        if !isInGamut {
            var lo = 0.0, hi = 1.0
            for _ in 0..<12 {
                let mid = (lo + hi) / 2
                if scalingChroma(by: mid).isInGamut { lo = mid } else { hi = mid }
            }
            fitted = scalingChroma(by: lo)
        }
        return fitted.linear.map(encodeSRGB)
    }

    public func scalingChroma(by k: Double) -> OKLab { OKLab(l: l, a: a * k, b: b * k) }
}

/// An 8-bit sRGB colour, written as "#rrggbb".
public struct RGB8: Sendable, Hashable, CustomStringConvertible {
    public var r, g, b: UInt8

    public init(r: UInt8, g: UInt8, b: UInt8) {
        self.r = r
        self.g = g
        self.b = b
    }

    public var description: String {
        "#" + [r, g, b].map { ($0 < 16 ? "0" : "") + String($0, radix: 16) }.joined()
    }
}

func encodeSRGB(_ v: Double) -> Double {
    let x = min(1, max(0, v))
    return x <= 0.0031308 ? 12.92 * x : 1.055 * pow(x, 1 / 2.4) - 0.055
}

/// JavaScript's `Math.round`: halves go up, including for negative numbers.
func jsRound(_ v: Double) -> Double {
    let f = v.rounded(.down)
    return v - f >= 0.5 ? f + 1 : f
}
