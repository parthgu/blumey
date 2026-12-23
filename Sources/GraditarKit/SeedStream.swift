/// Seeded numbers, bit for bit the same as graditar's JavaScript.
///
/// JavaScript's `Math.imul` and `>>>` work on 32-bit integers that wrap around,
/// which is what `UInt32` with `&*`, `&+` and `>>` does here.
public struct SeedStream: Sendable {
    let hash: UInt32

    init(hash: UInt32) {
        self.hash = hash
    }

    public init(seed: String) {
        var h: UInt32 = 0x9e37_79b9
        // `charCodeAt` and `length` count UTF-16 code units, not characters.
        for unit in seed.utf16 {
            h = (h ^ UInt32(unit)) &* 0x5bd1_e995
            h = (h << 13) | (h >> 19)
        }
        hash = Self.mix(h ^ UInt32(truncatingIfNeeded: seed.utf16.count))
    }

    /// The n-th number (0 to 1) of the stream, addressed by index.
    public func unit(_ n: Int) -> Double {
        let step = UInt32(truncatingIfNeeded: n + 1) &* 0x9e37_79b9
        return Double(Self.mix(hash &+ step)) / 4_294_967_296
    }

    static func mix(_ value: UInt32) -> UInt32 {
        var h = value
        h ^= h >> 16
        h = h &* 0x21f0_aaad
        h ^= h >> 15
        h = h &* 0x735a_2d97
        h ^= h >> 15
        return h
    }
}
