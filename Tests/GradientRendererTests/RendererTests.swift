import CoreGraphics
import GraditarKit
import Metal
import XCTest

@testable import GradientRenderer

final class RendererTests: XCTestCase {
    private func pixels(_ image: CGImage) -> [UInt8] {
        [UInt8](image.dataProvider!.data! as Data)
    }

    private func meanDifference(_ a: CGImage, _ b: CGImage) -> Double {
        let sum = zip(pixels(a), pixels(b)).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
        return Double(sum) / Double(a.width * a.height * 3)
    }

    func testPaletteHoldsTheExactGraditarColours() {
        for seed in ["blumey", "parth", "mint", "12/23/2026", ""] {
            let spec = GraditarSpec(seed: seed)
            let palette = Palette(spec)
            let count = palette.colors.count
            let shown = (0..<count).map { i -> String in
                let v = palette.color(position: Double(i) / Double(count - 1), shade: 0)
                    .encodedSRGB.map { UInt8(($0 * 255).rounded()) }
                return RGB8(r: v[0], g: v[1], b: v[2]).description
            }
            XCTAssertEqual(shown.sorted(), spec.colors.map(\.description).sorted(), seed)
        }
    }

    func testBlendsNeverPassThroughGrey() {
        for i in 0..<500 {
            let palette = Palette(GraditarSpec(seed: "seed-\(i)"))
            for (from, to) in zip(palette.colors, palette.colors.dropFirst()) {
                let weakest = (0...20).map { Palette.blend(from, to, Double($0) / 20).chroma }.min()!
                XCTAssertGreaterThan(weakest, 0.5 * min(from.chroma, to.chroma), "seed-\(i)")
            }
        }
    }

    func testToneChangesColoursButNotShapes() throws {
        let renderer = try GradientRenderer()
        for seed in ["blumey", "mint", "12/23/2026"] {
            let own = GraditarSpec(seed: seed)
            XCTAssertEqual(try renderer.makeScene(seed: seed).spec.colors, own.colors, "0 is graditar's own")
            for (tone, trait) in [(-1.0, 0.0), (1.0, 1.0)] {
                let scene = try renderer.makeScene(seed: seed, tone: tone)
                XCTAssertEqual(scene.spec[.tone], trait, accuracy: 1e-12)
                let same = Palette(own)
                let moved = Palette(scene.spec, orderedLike: own)
                XCTAssertEqual(moved.coverage, same.coverage)
                for (a, b) in zip(same.colors, moved.colors) {
                    XCTAssertLessThan(abs(Palette.turn(a, b)), 25, "\(seed): the order of hues must hold")
                }
            }
        }
    }

    func testSameSeedAndTimeGiveTheSamePicture() throws {
        let a = try GradientRenderer().image(seed: "blumey", time: 1_797_984_000, width: 160, height: 90)
        let b = try GradientRenderer().image(seed: "blumey", time: 1_797_984_000, width: 160, height: 90)
        XCTAssertEqual(pixels(a), pixels(b))
    }

    /// Real clock times are huge. Frames must still move, and move smoothly.
    func testMotionIsSmoothAtTodaysClock() throws {
        let renderer = try GradientRenderer()
        func frame(_ t: Double) throws -> CGImage {
            try renderer.image(seed: "blumey", time: 1_797_984_000 + t, width: 160, height: 90)
        }
        let first = try frame(0)
        XCTAssertLessThan(meanDifference(first, try frame(1.0 / 60)), 1)
        XCTAssertGreaterThan(meanDifference(first, try frame(30)), 10)
    }

    /// Time wraps inside every layer. Crossing a wrap must not show.
    func testNoJumpWhenTimeWraps() throws {
        let renderer = try GradientRenderer()
        let flow = try renderer.makeScene(seed: "blumey").flow
        var wraps = [1400.0, 620.0]
        for i in 0..<7 {
            wraps.append((Flow.period - flow.origins[i].z.wrapped(at: Flow.period)) / Flow.rates[i])
        }
        for wrap in wraps {
            let t = wrap / flow.seedSpeed
            let before = try renderer.image(seed: "blumey", time: t - 0.001, width: 160, height: 90)
            let after = try renderer.image(seed: "blumey", time: t + 0.001, width: 160, height: 90)
            XCTAssertLessThan(meanDifference(before, after), 0.5, "wrap at \(t)")
        }
    }

    func testCrossfadeStartsAtTheOldPictureAndEndsAtTheNew() throws {
        let renderer = try GradientRenderer()
        let canvas = Canvas()
        let old = try renderer.makeScene(seed: "borrow"), new = try renderer.makeScene(seed: "mint")
        var tuning = Tuning()
        tuning.grain = 0

        func draw(_ scene: GradientScene) throws -> [UInt8] {
            let d = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: GradientRenderer.pixelFormat, width: 160, height: 90, mipmapped: false)
            d.usage = .renderTarget
            d.storageMode = .shared
            let target = try XCTUnwrap(renderer.device.makeTexture(descriptor: d))
            let buffer = try XCTUnwrap(renderer.queue.makeCommandBuffer())
            renderer.encode(scene, time: 1000, tuning: tuning, on: canvas, into: target, buffer)
            buffer.commit()
            buffer.waitUntilCompleted()
            var bytes = [UInt8](repeating: 0, count: 160 * 90 * 4)
            target.getBytes(&bytes, bytesPerRow: 160 * 4, from: MTLRegionMake2D(0, 0, 160, 90), mipmapLevel: 0)
            return bytes
        }
        func distance(_ a: [UInt8], _ b: [UInt8]) -> Double {
            Double(zip(a, b).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }) / Double(a.count)
        }

        let before = try draw(old)
        canvas.beginFade(seconds: 0.5)
        let first = try draw(new)
        XCTAssertTrue(canvas.isFading)
        XCTAssertLessThan(distance(before, first), 2, "the first frame should still show the old picture")

        Thread.sleep(forTimeInterval: 0.6)
        let last = try draw(new)
        XCTAssertFalse(canvas.isFading)
        XCTAssertGreaterThan(distance(before, last), 20)
        XCTAssertEqual(last, try draw(new))
    }

    /// The grain layer must not tint or darken the picture.
    func testGrainTileIsBalanced() throws {
        let tile = try XCTUnwrap(GrainLayer.tile(strength: 0.022))
        let bytes = pixels(tile)
        var lighter = 0, darker = 0
        for i in stride(from: 0, to: bytes.count, by: 4) {
            if bytes[i] > 0 { lighter += Int(bytes[i + 3]) } else { darker += Int(bytes[i + 3]) }
        }
        XCTAssertGreaterThan(lighter, 0)
        XCTAssertEqual(Double(lighter) / Double(darker), 1, accuracy: 0.05)
    }
}
