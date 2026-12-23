import Foundation
import GradientRenderer
import ImageIO
import UniformTypeIdentifiers

let usage = """
    Draws one frame of a seed to a PNG.

    usage: blumey-render <seed> <output.png> [options]
      --time <seconds>   seconds since 1970 (default: now)
      --size <WxH>       pixels (default: 1600x900)
      --speed, --flow, --softness, --grain <number>
                         multiply the seed's own value (default: 1)
      --tone <number>    -1 pale, 0 the seed's own, 1 vivid (default: 0)
    """

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

var positional: [String] = []
var time = Date().timeIntervalSince1970
var (width, height) = (1600, 900)
var tuning = Tuning()

var arguments = CommandLine.arguments.dropFirst()
while let argument = arguments.popFirst() {
    guard argument.hasPrefix("--") else {
        positional.append(argument)
        continue
    }
    if argument == "--help" {
        print(usage)
        exit(0)
    }
    guard let text = arguments.popFirst() else { fail("\(argument) needs a value\n\n\(usage)") }
    if argument == "--size" {
        let parts = text.split(separator: "x").compactMap { Int($0) }
        guard parts.count == 2, parts.allSatisfy({ (1...16384).contains($0) }) else {
            fail("--size needs a value like 1600x900")
        }
        (width, height) = (parts[0], parts[1])
        continue
    }
    guard let number = Double(text), number.isFinite else { fail("\(argument) needs a number") }
    switch argument {
    case "--time": time = number
    case "--speed": tuning.speed = number
    case "--flow": tuning.flow = number
    case "--softness": tuning.softness = number
    case "--grain": tuning.grain = number
    case "--tone": tuning.tone = min(1, max(-1, number))
    default: fail("unknown option \(argument)\n\n\(usage)")
    }
}
guard positional.count == 2 else { fail(usage) }

do {
    let image = try GradientRenderer().image(
        seed: positional[0], time: time, width: width, height: height, tuning: tuning)
    let url = URL(fileURLWithPath: positional[1])
    guard
        let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { fail("cannot write to \(url.path)") }
    CGImageDestinationAddImage(file, image, nil)
    guard CGImageDestinationFinalize(file) else { fail("cannot write to \(url.path)") }
} catch {
    fail("\(error)")
}
