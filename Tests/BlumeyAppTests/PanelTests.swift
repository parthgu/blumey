import AppKit
import GradientRenderer
import SwiftUI
import XCTest

@testable import BlumeyApp

/// Drives the real panel in a window far off every screen. SwiftUI ignores drags
/// there, so dragging a slider has to be tried by hand.
@MainActor
final class PanelTests: XCTestCase {
    private var window: NSWindow!
    private var model: AppModel!
    private var suite = ""

    override func setUp() async throws {
        suite = "blumey-tests-\(UUID().uuidString)"
        model = AppModel(defaults: UserDefaults(suiteName: suite)!)
    }

    override func tearDown() async throws {
        window?.close()
        window = nil
        UserDefaults().removePersistentDomain(forName: suite)
    }

    private func open(_ view: some View) {
        let host = NSHostingView(rootView: view)
        window = KeyWindow(
            contentRect: NSRect(origin: NSPoint(x: -9000, y: -9000), size: host.fittingSize),
            styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderBack(nil)
        settle()
    }

    private final class KeyWindow: NSWindow {
        override var canBecomeKey: Bool { true }
    }

    private func settle() {
        window.contentView?.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    }

    private func click(_ x: Double, _ y: Double) {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(
                NSEvent.mouseEvent(
                    with: type, location: NSPoint(x: x, y: y), modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
            settle()
        }
    }

    func testPickerAndSwitchAnswerClicks() {
        var mode = "a", isOn = false
        open(
            PartPicker(
                label: "Mode", options: [("a", "A"), ("b", "B")], selection: Binding { mode } set: { mode = $0 }
            )
            .frame(width: 200))
        click(150, 13)
        XCTAssertEqual(mode, "b")
        window.close()
        open(
            Toggle("Switch", isOn: Binding { isOn } set: { isOn = $0 })
                .toggleStyle(PartToggleStyle()).frame(width: 200))
        click(190, 9)
        XCTAssertTrue(isOn)
        click(20, 9)
        XCTAssertFalse(isOn, "the name works as well as the switch")
    }

    func testScalesGoThereAndBack() {
        for scale in [Scale.speed, .flow, .tone, .grain] {
            XCTAssertEqual(scale.value(at: 0), scale.low)
            XCTAssertEqual(scale.value(at: 0.5), scale.middle)
            XCTAssertEqual(scale.value(at: 1), scale.high)
            for p in [0.0, 0.1, 0.4, 0.5, 0.7, 1.0] {
                XCTAssertEqual(scale.position(of: scale.value(at: p)), p, accuracy: 1e-9)
            }
        }
        let own = Tuning()
        XCTAssertEqual(
            [own.speed, own.flow, own.tone, own.grain],
            [Scale.speed, .flow, .tone, .grain].map(\.middle), "the middle is the seed's own value")
    }

    private func panelView() throws -> PanelView {
        PanelView(
            model: model, delegate: AppDelegate(), renderer: try GradientRenderer(),
            displayShape: 1.6, isIconHidden: false)
    }

    private func openPanel() throws { open(try panelView()) }

    func testTypingInThePanelChangesTheSeed() throws {
        try openPanel()
        window.makeKey()
        let field = try XCTUnwrap(find(NSTextField.self, in: window.contentView!) { $0.isEditable })
        XCTAssertEqual(field.stringValue, model.today)
        XCTAssertTrue(window.makeFirstResponder(field))
        let editor = try XCTUnwrap(field.currentEditor() as? NSTextView)
        editor.selectAll(nil)
        for letter in "ada" {
            editor.insertText(String(letter), replacementRange: editor.selectedRange())
            settle()
        }
        XCTAssertEqual(model.customSeed, "ada")
        XCTAssertEqual(model.history, [nil])
    }

    private func find<T: NSView>(_ type: T.Type, in view: NSView, where matches: (T) -> Bool) -> T? {
        if let view = view as? T, matches(view) { return view }
        for child in view.subviews {
            if let found = find(type, in: child, where: matches) { return found }
        }
        return nil
    }

    func testPanelKeepsItsSizeWhateverItShows() throws {
        try openPanel()
        let size = window.contentView!.fittingSize
        XCTAssertEqual(size.width, PanelView.width)
        XCTAssertLessThan(size.height, 700, "it has to fit a small laptop")
        model.show(String(repeating: "a very long seed ", count: 30))
        for i in 0..<20 {
            model.show("seed \(i)")
            model.toggleFavourite()
        }
        model.tuning.tone = 1
        model.conditions.isLowPowerMode = true
        settle()
        XCTAssertEqual(window.contentView!.fittingSize, size)
    }

    /// The panel is built again each time it opens, so a closed one has to go.
    func testClosedWindowsLetGoOfTheirGradient() throws {
        let renderer = try GradientRenderer()
        weak var gradient: GradientView?
        autoreleasepool {
            let screen = NSScreen.screens[0]
            let window = WallpaperWindow(screen: screen, view: GradientView(seed: "a", renderer: renderer))
            window.setFrameOrigin(NSPoint(x: -9000, y: -9000))
            gradient = window.gradient
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            window.close()
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        XCTAssertNil(gradient)

        weak var preview: GradientView?
        try autoreleasepool {
            let content = NSHostingView(rootView: try panelView())
            let panel = Panel(content: content)
            panel.setFrame(NSRect(origin: NSPoint(x: -9000, y: -9000), size: content.fittingSize), display: true)
            panel.orderBack(nil)
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            preview = find(GradientView.self, in: content) { _ in true }
            XCTAssertNotNil(preview)
            panel.close()
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        XCTAssertNil(preview)
    }

    func testPanelStaysOnScreen() {
        let area = NSRect(x: 0, y: 0, width: 1800, height: 1130), size = NSSize(width: 324, height: 600)
        func x(_ icon: Double?) -> Double {
            PanelController.origin(
                for: size, icon: icon.map { NSRect(x: $0, y: 1130, width: 30, height: 38) }, in: area
            ).x
        }
        XCTAssertEqual(x(1000), 1000 + 15 - 162)
        XCTAssertEqual(x(1780), 1800 - 324 - 8, "never past the right edge")
        XCTAssertEqual(x(nil), 1800 - 324 - 8, "the corner, when there is no icon to hang from")
    }
}
