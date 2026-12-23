import AppKit
import GradientRenderer
import SwiftUI

/// Milestone 1: the gradient in a plain window, with temporary tuning controls.
@main
struct BlumeyApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var model = PrototypeModel()

    var body: some SwiftUI.Scene {
        Window("Blumey", id: "prototype") {
            PrototypeView(model: model)
        }
        .defaultSize(width: 1280, height: 800)
        .commands {
            CommandGroup(before: .toolbar) {
                Button(model.showsControls ? "Hide Controls" : "Show Controls") {
                    model.showsControls.toggle()
                }
                .keyboardShortcut("\\")
                Button("Shuffle") { model.shuffle() }
                    .keyboardShortcut("r")
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Needed when started with `swift run`, outside an app bundle.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }
}

@MainActor @Observable
final class PrototypeModel {
    var seed = PrototypeModel.today
    var tuning = Tuning()
    var showsControls = true
    /// Goes up each time the picture should return to the shared clock.
    private(set) var clockResets = 0

    /// The local date, such as 2026-12-22, whatever calendar the Mac uses.
    static var today: String {
        let date = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: .now)
        return String(format: "%04d-%02d-%02d", date.year!, date.month!, date.day!)
    }

    func reset() {
        tuning = Tuning()
        clockResets += 1
    }

    /// A made-up word, short enough to say out loud and share.
    func shuffle() {
        let starts = ["b", "br", "c", "d", "f", "fl", "g", "h", "k", "l", "m", "n", "p", "r", "s", "st", "t", "v", "z"]
        let vowels = ["a", "e", "i", "o", "u"]
        let ends = ["", "", "l", "m", "n", "r", "s"]
        seed = (0..<Int.random(in: 2...3)).map { _ in starts.randomElement()! + vowels.randomElement()! }
            .joined() + ends.randomElement()!
    }
}

struct PrototypeView: View {
    @Bindable var model: PrototypeModel

    var body: some View {
        GradientSurface(seed: model.seed, tuning: model.tuning, clockResets: model.clockResets)
            .ignoresSafeArea()
            .onTapGesture { model.showsControls.toggle() }
            .overlay(alignment: .bottomLeading) {
                if model.showsControls {
                    ControlPanel(model: model).padding(20)
                }
            }
            .frame(minWidth: 480, minHeight: 360)
    }
}

private struct ControlPanel: View {
    @Bindable var model: PrototypeModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                TextField("Seed", text: $model.seed)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                Button("Shuffle") { model.shuffle() }
                Button("Today") { model.seed = PrototypeModel.today }
            }
            Grid(alignment: .leading, verticalSpacing: 6) {
                row("Speed", $model.tuning.speed, 0...4)
                row("Flow", $model.tuning.flow, 0...2)
                row("Softness", $model.tuning.softness, 0.2...2.5)
                row("Grain", $model.tuning.grain, 0...3)
            }
            HStack {
                Text("1.00 is the seed's own value. Click the gradient to hide this.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Reset") { model.reset() }.controlSize(.small)
            }
        }
        .tint(.gray)
        .padding(14)
        .frame(width: 400)
        .background(.regularMaterial, in: .rect(cornerRadius: 12))
    }

    private func row(_ name: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        GridRow {
            Text(name)
            Slider(value: value, in: range) { Text(name) }.labelsHidden()
            Text(value.wrappedValue, format: .number.precision(.fractionLength(2)))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }
}

/// Puts the AppKit gradient view inside SwiftUI.
private struct GradientSurface: NSViewRepresentable {
    let seed: String
    let tuning: Tuning
    let clockResets: Int

    final class Coordinator { var clockResets = 0 }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> GradientView {
        do {
            return GradientView(seed: seed, renderer: try GradientRenderer())
        } catch {
            fatalError("Blumey needs a Mac with Metal graphics: \(error)")
        }
    }

    func updateNSView(_ view: GradientView, context: Context) {
        view.seed = seed
        view.tuning = tuning
        if context.coordinator.clockResets != clockResets {
            context.coordinator.clockResets = clockResets
            view.resetClock()
        }
    }
}
