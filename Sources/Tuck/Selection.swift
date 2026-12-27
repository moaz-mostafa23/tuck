import AppKit
import ApplicationServices
import Carbon.HIToolbox
import TuckCore

enum Keystroke {
    enum Key: CGKeyCode { case c = 8, v = 9 }

    static func command(_ key: Key) {
        let source = CGEventSource(stateID: .privateState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: key.rawValue, keyDown: down)
            event?.flags = .maskCommand
            event?.post(tap: .cghidEventTap)
        }
    }
}

/// Reads the selected text of the app in front.
enum Selection {
    case text(String, Source)
    case nothing
    case secure

    static func read() async -> Selection {
        guard let app = NSWorkspace.shared.frontmostApplication else { return .nothing }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.25)
        let focused: AXUIElement? = attribute(element, kAXFocusedUIElementAttribute)

        let subrole: String? = focused.flatMap { attribute($0, kAXSubroleAttribute) }
        if IsSecureEventInputEnabled() || subrole == kAXSecureTextFieldSubrole { return .secure }

        let source = source(of: app, element: element, focused: focused)
        let selected: String? = focused.flatMap { attribute($0, kAXSelectedTextAttribute) }
        if let selected, !selected.isEmpty { return .text(selected, source) }

        // Native text fields answer reliably, so empty means empty. Web-based apps often answer
        // "empty" or nothing at all while text is selected, so ask those with Command-C.
        let role: String? = focused.flatMap { attribute($0, kAXRoleAttribute) }
        let isNativeField = selected != nil && [kAXTextFieldRole, kAXTextAreaRole].contains(role) && !isWebBased(app)
        // In Finder, Command-C copies files rather than text.
        if isNativeField || app.bundleIdentifier == "com.apple.finder" { return .nothing }
        if let copied = await copySelection(), !copied.isEmpty { return .text(copied, source) }
        return .nothing
    }

    // MARK: Command-C fallback

    /// Copies the selection, then puts back what was on the clipboard.
    private static func copySelection() async -> String? {
        let board = NSPasteboard.general
        guard board.accessBehavior != .alwaysDeny else { return nil }
        let previous = (board.pasteboardItems ?? []).map { item in
            item.types.compactMap { type in item.data(forType: type).map { (type, $0) } }
        }
        let before = board.changeCount
        Keystroke.command(.c)
        for _ in 0..<25 where board.changeCount == before { try? await Task.sleep(for: .milliseconds(10)) }
        guard board.changeCount != before else { return nil }
        try? await Task.sleep(for: .milliseconds(20))
        let text = copiedWithoutSelection(board) ? nil : board.string(forType: .string)

        board.clearContents()
        board.writeObjects(previous.map { contents in
            let item = NSPasteboardItem()
            for (type, data) in contents { item.setData(data, forType: type) }
            // Tells clipboard managers such as Maccy to ignore this write.
            item.setData(Data(), forType: .init("org.nspasteboard.TransientType"))
            return item
        })
        return text
    }

    /// VS Code and Cursor copy the whole line when nothing is selected, and say so in their own data.
    private static func copiedWithoutSelection(_ board: NSPasteboard) -> Bool {
        guard let data = board.data(forType: .init("org.chromium.web-custom-data")),
              let marker = "\"isFromEmptySelection\":true".data(using: .utf16LittleEndian) else { return false }
        return data.range(of: marker) != nil
    }

    private static func isWebBased(_ app: NSRunningApplication) -> Bool {
        guard let frameworks = app.bundleURL?.appending(path: "Contents/Frameworks") else { return false }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: frameworks.path)) ?? []
        return names.contains { $0.hasPrefix("Electron Framework") || $0.hasPrefix("Google Chrome Framework") || $0.hasPrefix("Chromium Embedded") }
    }

    // MARK: Where it came from

    private static func source(of app: NSRunningApplication, element: AXUIElement, focused: AXUIElement?) -> Source {
        let window: AXUIElement? = attribute(element, kAXFocusedWindowAttribute)
        let title: String? = window.flatMap { attribute($0, kAXTitleAttribute) }
        let name = app.localizedName ?? "Unknown app"
        return Source(
            app: name,
            title: title.flatMap { cleanTitle($0, app: name) },
            url: focused.flatMap(pageURL) ?? window.flatMap(windowURL)
        )
    }

    /// Browsers add their own name, and sometimes the profile's, after the page title.
    private static func cleanTitle(_ title: String, app: String) -> String? {
        let end = title.range(of: " - \(app)", options: .backwards)?.lowerBound ?? title.endIndex
        return end == title.startIndex ? nil : String(title[..<end])
    }

    /// Chrome doesn't report a focused element until an assistive app has switched its full
    /// accessibility on, so ask the window for its document, then look for the page inside it.
    private static func windowURL(_ window: AXUIElement) -> String? {
        if let document: String = attribute(window, kAXDocumentAttribute), let url = webURL(URL(string: document)) { return url }
        var queue = [window], visited = 0
        while !queue.isEmpty, visited < 120 {
            let element = queue.removeFirst()
            visited += 1
            let role: String? = attribute(element, kAXRoleAttribute)
            if role == "AXWebArea" { return webURL(attribute(element, kAXURLAttribute)) }
            queue += (attribute(element, kAXChildrenAttribute) as [AXUIElement]?) ?? []
        }
        return nil
    }

    private static func webURL(_ url: URL?) -> String? {
        guard let url, ["http", "https"].contains(url.scheme) else { return nil }
        return url.absoluteString
    }

    /// Walks up from the focused element to the web page that contains it.
    private static func pageURL(_ start: AXUIElement) -> String? {
        var current: AXUIElement? = start
        for _ in 0..<40 {
            guard let element = current else { return nil }
            let role: String? = attribute(element, kAXRoleAttribute)
            if role == "AXWebArea", let url: URL = attribute(element, kAXURLAttribute) { return webURL(url) }
            current = attribute(element, kAXParentAttribute)
        }
        return nil
    }

    private static func attribute<T>(_ element: AXUIElement, _ name: String) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success, let value else { return nil }
        if T.self == AXUIElement.self, CFGetTypeID(value) != AXUIElementGetTypeID() { return nil }
        return value as? T
    }
}
