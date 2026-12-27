import AppKit
import SwiftUI

/// A short confirmation beside the pointer. It never takes focus or clicks.
final class Toast {
    private let panel: NSPanel
    private var hide: Task<Void, Never>?

    init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
    }

    func show(_ message: String) {
        hide?.cancel()
        let view = NSHostingView(rootView: ToastView(message: message))
        let size = view.fittingSize
        let mouse = NSEvent.mouseLocation
        let area = (NSScreen.screens.first { $0.frame.contains(mouse) } ?? .main)?.visibleFrame ?? .zero
        panel.contentView = view
        panel.setFrame(NSRect(
            x: min(max(mouse.x + 14, area.minX + 8), area.maxX - size.width - 8),
            y: min(max(mouse.y - size.height - 14, area.minY + 8), area.maxY - size.height - 8),
            width: size.width, height: size.height
        ), display: true)
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        NSAccessibility.post(element: panel, notification: .announcementRequested, userInfo: [
            .announcement: message, .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
        hide = Task {
            try? await Task.sleep(for: .milliseconds(1300))
            guard !Task.isCancelled else { return }
            panel.orderOut(nil)
        }
    }
}

private struct ToastView: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(Theme.text)
            .lineLimit(3)
            .frame(maxWidth: 320)
            .fixedSize()
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(Theme.ground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .modifier(Stitch(radius: 10, isOn: true))
    }
}
