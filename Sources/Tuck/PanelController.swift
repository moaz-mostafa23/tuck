import AppKit
import SwiftUI

/// A key window that leaves the app underneath active, so pasting lands where the cursor was.
private final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

final class PanelController: NSObject, NSWindowDelegate {
    static let size = NSSize(width: 620, height: 460)

    private let model: PanelModel
    private let panel: FloatingPanel
    private var keys: Any?

    var isOpen: Bool { panel.isVisible }

    /// Built once at launch, so opening is instant.
    init(model: PanelModel) {
        self.model = model
        panel = FloatingPanel(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        super.init()
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.title = "Tuck"
        panel.delegate = self
        panel.contentView = NSHostingView(rootView: PanelView(model: model))
    }

    func open() {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? .main else { return }
        let area = screen.visibleFrame
        model.willOpen()
        panel.setFrameOrigin(NSPoint(
            x: area.midX - Self.size.width / 2,
            y: area.minY + (area.height - Self.size.height) * 0.62
        ))
        if keys == nil {
            keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, event.window === panel, model.handle(event) else { return event }
                return nil
            }
        }
        panel.makeKeyAndOrderFront(nil)
        panel.invalidateShadow()
    }

    func close() {
        panel.orderOut(nil)
        if let keys { NSEvent.removeMonitor(keys) }
        keys = nil
    }

    func windowDidResignKey(_ notification: Notification) { close() }
}
