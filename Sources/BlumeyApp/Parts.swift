import SwiftUI

/// The greys everything is made of. The gradient is the only colour.
enum Shade {
    static let panelTop = grey(0.955, 0.225)
    static let panelBottom = grey(0.865, 0.165)
    static let stripe = Color(nsColor: dynamic(NSColor(white: 0, alpha: 0.022), NSColor(white: 1, alpha: 0.016)))
    static let ink = grey(0.10, 0.95)
    static let inkSoft = grey(0.36, 0.67)
    static let line = Color(nsColor: dynamic(NSColor(white: 0, alpha: 0.13), NSColor(white: 0, alpha: 0.42)))
    /// The light edge under a groove, as if lit from above.
    static let lip = Color(nsColor: dynamic(NSColor(white: 1, alpha: 0.75), NSColor(white: 1, alpha: 0.07)))
    static let partTop = grey(1.0, 0.40)
    static let partBottom = grey(0.885, 0.30)
    static let partEdge = Color(nsColor: dynamic(NSColor(white: 0, alpha: 0.30), NSColor(white: 0, alpha: 0.60)))
    /// Knobs are the parts a hand goes to, so they stand out most.
    static let knobTop = grey(1.0, 0.86)
    static let knobBottom = grey(0.80, 0.58)
    static let groove = grey(0.76, 0.10)
    static let grooveFill = grey(0.40, 0.62)

    private static func grey(_ light: Double, _ dark: Double) -> Color {
        Color(nsColor: dynamic(NSColor(white: light, alpha: 1), NSColor(white: dark, alpha: 1)))
    }

    private static func dynamic(_ light: NSColor, _ dark: NSColor) -> NSColor {
        NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light }
    }
}

/// A raised part: lit from above, with a thin dark edge.
private struct Raised<S: InsettableShape>: View {
    let shape: S
    var isPressed = false
    var colors = [Shade.partTop, Shade.partBottom]

    var body: some View {
        shape
            .fill(
                LinearGradient(
                    colors: isPressed ? [Shade.partBottom, Shade.partBottom] : colors,
                    startPoint: .top, endPoint: .bottom)
            )
            .overlay {
                if isPressed {
                    // The shadow a pressed button gets from its own rim.
                    shape.strokeBorder(.black.opacity(0.35), lineWidth: 2).blur(radius: 1.5).clipShape(shape)
                }
            }
            .overlay(shape.strokeBorder(Shade.partEdge, lineWidth: 0.5))
            .shadow(color: .black.opacity(isPressed ? 0 : 0.16), radius: 0.8, y: 0.8)
    }
}

private struct Knob: View {
    let size: Double

    var body: some View {
        Raised(shape: .circle, colors: [Shade.knobTop, Shade.knobBottom]).frame(width: size, height: size)
    }
}

/// A slot cut into the panel.
private struct Groove<S: InsettableShape>: View {
    let shape: S
    var fill = Shade.groove

    var body: some View {
        shape
            .fill(fill)
            .overlay(shape.strokeBorder(.black.opacity(0.28), lineWidth: 1.5).blur(radius: 1).clipShape(shape))
            .overlay(shape.strokeBorder(Shade.line, lineWidth: 0.5))
            .background(shape.fill(Shade.lip).offset(y: 1))
    }
}

struct PartButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .lineLimit(1)
            .foregroundStyle(Shade.ink.opacity(isEnabled ? 1 : 0.38))
            .frame(maxWidth: .infinity, minHeight: 26)
            .background(Raised(shape: .rect(cornerRadius: 6), isPressed: configuration.isPressed))
            .offset(y: configuration.isPressed ? 0.5 : 0)
            .contentShape(.rect)
    }
}

/// Words that work as a button, for the quieter actions.
struct QuietButtonStyle: ButtonStyle {
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(isHovered || configuration.isPressed ? Shade.ink : Shade.inkSoft)
            .padding(.vertical, 4)
            .contentShape(.rect)
            .onHover { isHovered = $0 }
    }
}

/// Two or more labelled positions, one pushed in.
struct PartPicker<Value: Hashable>: View {
    let label: String
    let options: [(value: Value, name: String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.value) { option in
                let isOn = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    Text(option.name)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isOn ? Shade.ink : Shade.inkSoft)
                        .frame(maxWidth: .infinity, minHeight: 22)
                        .background { if isOn { Raised(shape: .rect(cornerRadius: 5)) } }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(Groove(shape: .rect(cornerRadius: 7), fill: Shade.groove.opacity(0.55)))
        .accessibilityRepresentation {
            Picker(selection: $selection) {
                ForEach(options, id: \.value) { Text($0.name).tag($0.value) }
            } label: {
                EmptyView()
            }
            .accessibilityLabel(label)
        }
    }
}

struct PartToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack {
                configuration.label
                Spacer(minLength: 8)
                Groove(shape: .capsule, fill: configuration.isOn ? Shade.grooveFill : Shade.groove)
                    .frame(width: 34, height: 18)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Knob(size: 18)
                    }
                    .animation(.easeOut(duration: 0.12), value: configuration.isOn)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

/// A slider's travel: the middle is always the seed's own value.
struct Scale: Equatable {
    var low, middle, high: Double

    static let speed = Scale(low: 0.25, middle: 1, high: 3)
    static let flow = Scale(low: 0, middle: 1, high: 2)
    static let tone = Scale(low: -1, middle: 0, high: 1)
    static let grain = Scale(low: 0, middle: 1, high: 3)

    func value(at position: Double) -> Double {
        let p = min(1, max(0, position))
        // The middle has a notch that is easy to land in.
        if abs(p - 0.5) < 0.025 { return middle }
        return p < 0.5 ? low + (middle - low) * p * 2 : middle + (high - middle) * (p - 0.5) * 2
    }

    func position(of value: Double) -> Double {
        let v = min(high, max(low, value))
        return v < middle ? (v - low) / (middle - low) / 2 : 0.5 + (v - middle) / (high - middle) / 2
    }
}

struct PartSlider: View {
    let name: String
    let scale: Scale
    @Binding var value: Double

    private let knob = 16.0

    var body: some View {
        GeometryReader { space in
            let travel = space.size.width - knob
            ZStack(alignment: .leading) {
                Rectangle().fill(Shade.inkSoft.opacity(0.55)).frame(width: 1, height: 14)
                    .offset(x: space.size.width / 2 - 0.5)
                Groove(shape: .capsule).frame(height: 5)
                Knob(size: knob)
                    .offset(x: travel * scale.position(of: value))
            }
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0).onChanged {
                    value = scale.value(at: ($0.location.x - knob / 2) / travel)
                })
        }
        .frame(height: 20)
        .accessibilityRepresentation {
            Slider(
                value: Binding { scale.position(of: value) } set: { value = scale.value(at: $0) },
                in: 0...1, step: 0.05
            ) { Text(name) }
        }
    }
}

/// The preview's glass: the one glossy thing in the panel.
struct Glass: View {
    let radius: Double

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        GeometryReader { space in
            ZStack(alignment: .top) {
                // Depth at the rim.
                shape.strokeBorder(.black.opacity(0.45), lineWidth: 3).blur(radius: 3)
                // The reflection of a window that isn't there.
                UnevenRoundedRectangle(
                    topLeadingRadius: radius - 3, bottomLeadingRadius: space.size.height * 0.22,
                    bottomTrailingRadius: space.size.height * 0.22, topTrailingRadius: radius - 3, style: .continuous
                )
                .fill(LinearGradient(colors: [.white.opacity(0.46), .white.opacity(0.06)], startPoint: .top, endPoint: .bottom))
                .frame(height: space.size.height * 0.42)
                .padding(3)
            }
            .clipShape(shape)
        }
        .overlay(shape.strokeBorder(.black.opacity(0.55), lineWidth: 0.75))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Faint pinstripes, two points apart.
struct Pinstripes: View {
    var body: some View {
        Canvas { context, size in
            var lines = Path()
            for y in stride(from: 0, to: size.height, by: 4) {
                lines.addRect(CGRect(x: 0, y: y, width: size.width, height: 2))
            }
            context.fill(lines, with: .color(Shade.stripe))
        }
        .accessibilityHidden(true)
    }
}
