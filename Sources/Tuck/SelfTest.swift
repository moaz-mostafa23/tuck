#if DEBUG
import AppKit
import TuckCore

/// Debug builds only: drives real apps with real key events and logs what Tuck did.
/// Stops as soon as an app other than the expected one is in front.
enum SelfTest {
    private struct WrongApp: Error { let front: String }

    static func run(store: Store, panel: PanelController, folder: URL) async {
        var lines: [String] = []
        func log(_ line: String) {
            lines.append(line)
            try? lines.joined(separator: "\n").write(to: folder.appending(path: "log.txt"), atomically: true, encoding: .utf8)
        }
        func check(_ name: String, _ ok: Bool, _ detail: String = "") { log("\(ok ? "PASS" : "FAIL") \(name) \(detail)") }
        /// Polls so timings reflect the app rather than fixed sleeps.
        func wait(_ condition: () -> Bool) async -> Int? {
            let start = ContinuousClock.now
            while ContinuousClock.now - start < .seconds(2) {
                if condition() { return Int((ContinuousClock.now - start) / .milliseconds(1)) }
                try? await Task.sleep(for: .milliseconds(4))
            }
            return nil
        }
        let running = Set(NSWorkspace.shared.runningApplications.map(\.processIdentifier))
        let board = NSPasteboard.general
        log("trusted=\(AXIsProcessTrusted()) clipboardAccess=\(board.accessBehavior.rawValue)")

        do {
            // Native app
            open(["-a", "TextEdit", folder.appending(path: "native.txt").path])
            try await front("com.apple.TextEdit")
            let expected = try String(contentsOf: folder.appending(path: "native.txt"), encoding: .utf8)
            try press(0, .maskCommand, in: "com.apple.TextEdit") // Command-A
            await pause(200)
            await doubleShift(.left)
            var ms = await wait { !store.items.isEmpty }
            check("capture in TextEdit", store.items.first?.text == expected, "\(ms ?? -1) ms, source \(store.items.first?.source as Any)")
            await pause(300)

            try press(124, [], in: "com.apple.TextEdit") // Right arrow drops the selection
            await pause(150)
            await doubleShift(.left)
            ms = await wait { panel.isOpen }
            check("no selection opens the panel", panel.isOpen, "\(ms ?? -1) ms")
            await pause(200)
            if panel.isOpen {
                try press(125, [], in: "com.apple.TextEdit"); await pause(80)
                try press(36, [], in: "com.apple.TextEdit")
                ms = await wait { textEditValue() == expected + expected }
                check("Return pastes back into TextEdit", ms != nil, "\(ms ?? -1) ms, panel open \(panel.isOpen)")
            }
            await doubleShift(.right)
            ms = await wait { panel.isOpen }
            check("right Shift opens the panel", panel.isOpen, "\(ms ?? -1) ms")
            await pause(200)
            await doubleShift(.left)
            ms = await wait { !panel.isOpen }
            check("double Shift closes the panel", !panel.isOpen, "\(ms ?? -1) ms")

            // Browser, in a throwaway profile
            open(["-na", "Google Chrome", "--args", "--user-data-dir=\(folder.path)/chrome", "--no-first-run",
                  "--no-default-browser-check", "http://localhost:8765/"])
            try await front("com.google.Chrome", notIn: running)
            await pause(2500)
            board.clearContents()
            board.setString("clipboard before", forType: .string)
            let count = store.items.count
            await doubleShift(.left)
            ms = await wait { store.items.count > count }
            check("capture in Chrome", store.items.first?.text == "Text selected on a web page.", "\(ms ?? -1) ms, source \(store.items.first?.source as Any), panel open \(panel.isOpen)")
            await pause(300)
            check("page title and link saved", store.items.first?.source == Source(app: "Google Chrome", title: "Tuck web test", url: "http://localhost:8765/"))
            check("clipboard left as it was", board.string(forType: .string) == "clipboard before")
            if panel.isOpen { panel.close(); await pause(200) }

            try press(7, [], in: "com.google.Chrome") // X clears the page's selection
            await pause(200)
            await doubleShift(.left)
            ms = await wait { panel.isOpen }
            check("no selection in Chrome opens the panel", panel.isOpen, "\(ms ?? -1) ms")
            panel.close()
            await pause(300)

            try press(35, [], in: "com.google.Chrome") // P selects the password field
            await pause(400)
            let before = store.items.count
            await doubleShift(.left)
            await pause(700)
            check("password field is not saved", store.items.count == before)
        } catch let error as WrongApp {
            log("STOPPED: \(error.front) was in front")
        } catch {
            log("STOPPED: \(error)")
        }
        for app in NSWorkspace.shared.runningApplications
        where ["com.apple.TextEdit", "com.google.Chrome"].contains(app.bundleIdentifier) && !running.contains(app.processIdentifier) {
            app.terminate()
        }
        log("END")
        await pause(300)
        NSApp.terminate(nil)
    }

    private static func pause(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }

    private static func open(_ arguments: [String]) {
        _ = try? Process.run(URL(filePath: "/usr/bin/open"), arguments: arguments)
    }

    private static func front(_ bundle: String, notIn old: Set<pid_t> = []) async throws {
        for _ in 0..<100 {
            if let app = NSWorkspace.shared.frontmostApplication, app.bundleIdentifier == bundle, !old.contains(app.processIdentifier) {
                return await pause(700)
            }
            await pause(80)
        }
        throw WrongApp(front: NSWorkspace.shared.frontmostApplication?.localizedName ?? "nothing")
    }

    private static func press(_ key: CGKeyCode, _ flags: CGEventFlags, in bundle: String) throws {
        let app = NSWorkspace.shared.frontmostApplication
        guard app?.bundleIdentifier == bundle else { throw WrongApp(front: app?.localizedName ?? "nothing") }
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
        }
    }

    private static func doubleShift(_ side: ShiftSide) async {
        for down in [true, false, true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: side == .left ? 56 : 60, keyDown: down)
            event?.type = .flagsChanged
            event?.flags = down ? CGEventFlags(rawValue: CGEventFlags.maskShift.rawValue | (side == .left ? 0x2 : 0x4)) : []
            event?.post(tap: .cghidEventTap)
            await pause(50)
        }
    }

    private static func textEditValue() -> String? {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.TextEdit").first else { return nil }
        var focused: CFTypeRef?, value: CFTypeRef?
        let element = AXUIElementCreateApplication(app.processIdentifier)
        guard AXUIElementCopyAttributeValue(element, kAXFocusedUIElementAttribute as CFString, &focused) == .success, let focused,
              AXUIElementCopyAttributeValue(focused as! AXUIElement, kAXValueAttribute as CFString, &value) == .success else { return nil }
        return value as? String
    }
}
#endif
