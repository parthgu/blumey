import GradientRenderer
import SwiftUI

/// Temporary controls for the wallpaper, until the menu bar panel exists.
struct AdjustView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                TextField("Seed", text: Binding(get: { model.seed }, set: { model.customSeed = $0 }))
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                Button("Shuffle") { model.shuffle() }
                Button("Daily") { model.customSeed = nil }
            }
            Grid(alignment: .leading, verticalSpacing: 6) {
                row("Speed", $model.tuning.speed, 0...4)
                row("Flow", $model.tuning.flow, 0...2)
                row("Softness", $model.tuning.softness, 0.2...2.5)
                row("Grain", $model.tuning.grain, 0...3)
            }
            HStack {
                Text(model.pauseReason?.label ?? "1.00 is the seed's own value.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Reset") { model.resetTuning() }.controlSize(.small)
            }
        }
        .tint(.gray)
        .padding(16)
        .frame(width: 420)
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
