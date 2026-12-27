import AppKit
import TuckCore

/// Watches Shift in every app. It only looks at which key changed; nothing typed is read or kept.
final class ShiftMonitor {
    var onDoubleTap: (ShiftSide) -> Void = { _ in }
    private var detector = DoubleTapDetector()
    private var monitors: [Any] = []

    func start() {
        guard monitors.isEmpty else { return }
        let events: NSEvent.EventTypeMask = [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: events, handler: { [weak self] in self?.handle($0) }) {
            monitors.append(global)
        }
        // Global monitors skip our own windows; this one lets a double tap close the open panel.
        if let local = NSEvent.addLocalMonitorForEvents(matching: events, handler: { [weak self] in self?.handle($0); return $0 }) {
            monitors.append(local)
        }
    }

    private func handle(_ event: NSEvent) {
        guard event.type == .flagsChanged, let side = Self.side(event.keyCode),
              event.modifierFlags.isDisjoint(with: [.command, .option, .control])
        else { return detector.interrupt() }

        if Self.isDown(side, event.modifierFlags) {
            detector.shiftDown(side, at: event.timestamp)
        } else if detector.shiftUp(side, at: event.timestamp) {
            onDoubleTap(side)
        }
    }

    private static func side(_ keyCode: UInt16) -> ShiftSide? {
        switch keyCode {
        case 56: .left
        case 60: .right
        default: nil
        }
    }

    private static func isDown(_ side: ShiftSide, _ flags: NSEvent.ModifierFlags) -> Bool {
        let left: UInt = 0x2, right: UInt = 0x4 // NX_DEVICELSHIFTKEYMASK, NX_DEVICERSHIFTKEYMASK
        if flags.rawValue & (left | right) == 0 { return flags.contains(.shift) }
        return flags.rawValue & (side == .left ? left : right) != 0
    }
}
