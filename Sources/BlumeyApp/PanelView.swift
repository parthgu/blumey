import GradientRenderer
import SwiftUI

/// Everything in the panel: the preview on top, controls or settings below it.
struct PanelView: View {
    @Bindable var model: AppModel
    let delegate: AppDelegate
    let renderer: GradientRenderer
    /// Width over height of the display the panel is on.
    let displayShape: Double
    let isIconHidden: Bool

    static let width = 324.0
    private static let margin = 14.0

    @State private var showsSettings = false

    var body: some View {
        VStack(spacing: 12) {
            preview
            // Both pages take the same room, so the panel never changes size.
            ZStack(alignment: .top) {
                controls
                    .opacity(showsSettings ? 0 : 1)
                    .disabled(showsSettings)
                    .accessibilityHidden(showsSettings)
                if showsSettings { SettingsPage(model: model, delegate: delegate) }
            }
            footer
        }
        .padding(Self.margin)
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(Shade.ink)
        .tint(.gray)
        .background {
            LinearGradient(colors: [Shade.panelTop, Shade.panelBottom], startPoint: .top, endPoint: .bottom)
            Pinstripes()
        }
        .clipShape(.rect(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.black.opacity(0.35), lineWidth: 0.5)
        }
    }

    // MARK: Preview

    private var preview: some View {
        // A small copy of the whole display, so it has the display's shape.
        let widest = Self.width - 2 * Self.margin
        let width = min(widest, 230 * displayShape)
        return LivePreview(model: model, renderer: renderer)
            .frame(width: width, height: (width / displayShape).rounded())
            .clipShape(.rect(cornerRadius: 9, style: .continuous))
            .overlay(Glass(radius: 9))
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Shade.lip).offset(y: 1.5))
            .frame(maxWidth: .infinity)
            .accessibilityElement()
            .accessibilityLabel("Preview of \(model.seed)")
            .accessibilityAddTraits(.isImage)
    }

    // MARK: Controls

    private var controls: some View {
        VStack(spacing: 12) {
            SeedField(model: model)
            VStack(alignment: .leading, spacing: 6) {
                PartPicker(
                    label: "Mode", options: [(true, "Daily"), (false, "Custom")],
                    selection: Binding {
                        model.customSeed == nil
                    } set: { isDaily in
                        if isDaily { model.show(nil) } else { model.showCustom() }
                    })
                Text(
                    model.customSeed == nil
                        ? "Today's date. It changes at midnight." : "Any text works. Same text, same colours."
                )
                .modifier(Caption())
            }
            HStack(spacing: 8) {
                Button("Previous") { model.goBack() }.disabled(model.history.isEmpty)
                Button("Shuffle") { model.shuffle() }
            }
            .buttonStyle(PartButtonStyle())
            Rule()
            Favourites(model: model, renderer: renderer)
            Rule()
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                slider("Speed", .speed, $model.tuning.speed)
                slider("Flow", .flow, $model.tuning.flow)
                slider("Tone", .tone, $model.tuning.tone)
            }
            HStack(spacing: 8) {
                CopyLinkButton(seed: model.seed)
                Button("Save Image…") { delegate.saveImage() }
                Button(model.isPausedByUser ? "Resume" : "Pause") { model.isPausedByUser.toggle() }
            }
            .buttonStyle(PartButtonStyle())
        }
    }

    private func slider(_ name: String, _ scale: Scale, _ value: Binding<Double>) -> some View {
        GridRow {
            Text(name).font(.system(size: 12)).accessibilityHidden(true)
            PartSlider(name: name, scale: scale, value: value)
        }
    }

    // MARK: Footer

    private var footer: some View {
        VStack(alignment: .leading, spacing: 4) {
            if isIconHidden {
                Text("The menu bar is full, so the icon is hidden. Open Blumey again to get back here.")
                    .modifier(Caption())
            }
            HStack(spacing: 14) {
                Text(model.pauseReason?.label ?? "Moving").modifier(Caption()).lineLimit(1)
                Spacer(minLength: 0)
                if model.isTuned && !showsSettings {
                    Button("Reset") { model.resetTuning() }
                        .help("Put the sliders back in the middle")
                        .accessibilityLabel("Reset Sliders")
                }
                Button(showsSettings ? "Done" : "Settings") { showsSettings.toggle() }
                Button("Quit") { NSApp.terminate(nil) }
            }
            .buttonStyle(QuietButtonStyle())
        }
    }
}

/// Small and grey, like the name under a file.
struct Caption: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.system(size: 11))
            .foregroundStyle(Shade.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct Rule: View {
    var body: some View {
        VStack(spacing: 0) {
            Shade.line.frame(height: 0.5)
            Shade.lip.frame(height: 0.5)
        }
    }
}

// MARK: Seed

private struct SeedField: View {
    @Bindable var model: AppModel
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            TextField(
                "Seed", text: Binding { model.seed } set: { model.type($0) },
                prompt: Text("Type anything").foregroundStyle(Shade.inkSoft.opacity(0.7))
            )
                .textFieldStyle(.plain)
                .font(.system(size: 22, weight: .semibold))
                .tracking(-0.5)
                .autocorrectionDisabled()
                .focused($isFocused)
                .onSubmit {
                    model.finishTyping()
                    isFocused = false
                }
                .onChange(of: isFocused) { if !isFocused { model.finishTyping() } }
                .accessibilityLabel("Seed")
            Button {
                model.toggleFavourite()
            } label: {
                Image(systemName: model.isFavourite ? "star.fill" : "star")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(model.isFavourite ? Shade.ink : Shade.inkSoft)
                    .frame(width: 26, height: 26)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help(model.isFavourite ? "Remove from Favourites" : "Add to Favourites")
            .accessibilityLabel(model.isFavourite ? "Remove from Favourites" : "Add to Favourites")
        }
        .padding(.bottom, 3)
        .overlay(alignment: .bottom) {
            // Only darkens while typing. The text itself stays put.
            (isFocused ? Shade.ink : Shade.line).frame(height: isFocused ? 1.5 : 1)
        }
    }
}

// MARK: Favourites

private struct Favourites: View {
    let model: AppModel
    let renderer: GradientRenderer

    var body: some View {
        Group {
            if model.favourites.isEmpty {
                Text("No favourites yet. The star keeps one.")
                    .modifier(Caption())
                    .frame(maxWidth: .infinity)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(model.favourites, id: \.self) { seed in
                            FavouriteButton(model: model, seed: seed, picture: picture(seed))
                        }
                    }
                }
            }
        }
        .frame(height: 56)
    }

    private func picture(_ seed: String) -> CGImage? {
        Thumbnails.shared.picture(seed: seed, tone: model.tuning.tone, renderer: renderer)
    }
}

private struct FavouriteButton: View {
    let model: AppModel
    let seed: String
    let picture: CGImage?

    var body: some View {
        let isShowing = model.seed == seed
        Button {
            model.show(seed)
        } label: {
            VStack(spacing: 3) {
                ZStack {
                    if let picture {
                        Image(decorative: picture, scale: 2).resizable()
                    } else {
                        Shade.groove
                    }
                }
                .frame(width: 58, height: 36)
                .clipShape(.rect(cornerRadius: 5, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(isShowing ? Shade.ink : .black.opacity(0.35), lineWidth: isShowing ? 2 : 0.5)
                }
                Text(seed.isEmpty ? "(empty)" : seed)
                    .font(.system(size: 10))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(isShowing ? Shade.ink : Shade.inkSoft)
                    .frame(width: 58)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(seed)
        .contextMenu {
            Button("Remove from Favourites") { model.removeFavourite(seed) }
        }
        .accessibilityLabel(seed)
        .accessibilityAddTraits(isShowing ? .isSelected : [])
    }
}

/// Small stills of seeds, drawn once each.
@MainActor
final class Thumbnails {
    static let shared = Thumbnails()
    private let cache = NSCache<NSString, CGImage>()

    func picture(seed: String, tone: Double, renderer: GradientRenderer) -> CGImage? {
        // Coarse steps, so that dragging Tone doesn't redraw every one each time.
        let tone = (tone * 10).rounded() / 10
        let key = "\(tone) \(seed)" as NSString
        if let known = cache.object(forKey: key) { return known }
        // Any fixed moment will do. It only has to look the same every time.
        let made = try? renderer.image(
            seed: seed, time: 0, width: 116, height: 72, tuning: Tuning(grain: 0, tone: tone))
        if let made { cache.setObject(made, forKey: key) }
        return made
    }
}

// MARK: Sharing

private struct CopyLinkButton: View {
    let seed: String
    @State private var isCopied = false

    var body: some View {
        Button(isCopied ? "Copied" : "Copy Link") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(SeedLink.web(seed).absoluteString, forType: .string)
            isCopied = true
        }
        .task(id: isCopied) {
            guard isCopied else { return }
            try? await Task.sleep(for: .seconds(1.5))
            isCopied = false
        }
    }
}

// MARK: The moving picture

/// Keeps moving on battery, when the wallpaper itself stands still. It is tiny,
/// it is only drawn while the panel is open, and the sliders need something to show.
private struct LivePreview: NSViewRepresentable {
    let model: AppModel
    let renderer: GradientRenderer

    func makeNSView(context: Context) -> GradientView {
        let view = GradientView(seed: model.seed, renderer: renderer)
        view.frameRate = 30
        update(view)
        return view
    }

    func updateNSView(_ view: GradientView, context: Context) { update(view) }

    private func update(_ view: GradientView) {
        view.clockOffset = model.clockOffset
        view.tuning = model.tuning
        view.seed = model.seed
        view.isPaused = model.isPausedByUser
    }
}
