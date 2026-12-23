import ServiceManagement
import SwiftUI

struct SettingsPage: View {
    @Bindable var model: AppModel
    let delegate: AppDelegate

    @State private var isInstalled = Screensaver.isInstalled
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("Settings").font(.system(size: 22, weight: .semibold)).tracking(-0.5)
                .accessibilityAddTraits(.isHeader)
            Rule()
            Group {
                Toggle("Open at Login", isOn: Binding { opensAtLogin } set: { setOpensAtLogin($0) })
                Toggle("Pause on Battery", isOn: $model.pausesOnBattery)
                VStack(alignment: .leading, spacing: 4) {
                    Toggle("Show on Lock Screen", isOn: delegate.showsOnLockScreen)
                    Text("A still, kept as your system wallpaper. Turn it off to get your old one back.")
                        .modifier(Caption())
                }
            }
            .toggleStyle(PartToggleStyle())
            .font(.system(size: 12))
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Screensaver").font(.system(size: 12))
                    Spacer()
                    Button(isInstalled ? "Choose…" : "Install…") { installScreensaver() }
                        .buttonStyle(PartButtonStyle())
                        .accessibilityLabel(isInstalled ? "Choose Screensaver" : "Install Screensaver")
                        .frame(width: 88)
                }
                Text("The same picture, moving. In System Settings: Screen Saver…, Other, Show All, Blumey.")
                    .modifier(Caption())
            }
            Rule()
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Frame Rate").font(.system(size: 12)).accessibilityHidden(true)
                    Spacer()
                    PartPicker(
                        label: "Frame Rate", options: [(30, "30"), (60, "60")], selection: $model.frameRateCap
                    )
                    .frame(width: 120)
                }
                Text("30 does half the work. Tight edges look a little less smooth.").modifier(Caption())
            }
            HStack(spacing: 12) {
                Text("Grain").font(.system(size: 12)).accessibilityHidden(true)
                PartSlider(name: "Grain", scale: .grain, value: $model.tuning.grain)
            }
            Spacer(minLength: 0)
        }
    }

    private func installScreensaver() {
        do {
            try Screensaver.install()
            isInstalled = true
            Screensaver.openSettings()
        } catch {
            delegate.show(error)
        }
    }

    private func setOpensAtLogin(_ isOn: Bool) {
        do {
            if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            delegate.show(error)
        }
        // macOS has the last word, and may want the user to allow it first.
        opensAtLogin = SMAppService.mainApp.status == .enabled
        if isOn, SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }
}
