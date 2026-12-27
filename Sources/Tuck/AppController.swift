import AppKit
import TuckCore
import ServiceManagement

final class AppController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let store = Store(folder: AppController.dataFolder)
    private lazy var model = PanelModel(store: store)
    private lazy var panel = PanelController(model: model)
    private let toast = Toast()
    private let shift = ShiftMonitor()
    private var statusItem: NSStatusItem?
    private var isCapturing = false

    /// `TUCK_HOME` points a test run at a separate folder.
    private static var dataFolder: URL {
        if let path = ProcessInfo.processInfo.environment["TUCK_HOME"] { return URL(filePath: path) }
        return FileManager.default.homeDirectoryForCurrentUser.appending(path: ".tuck")
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = editMenu()
        installStatusItem()
        model.paste = { [weak self] in self?.paste($0) }
        model.copy = { [weak self] in self?.copy($0) }
        model.close = { [weak self] in self?.panel.close() }
        shift.onDoubleTap = { [weak self] in self?.doubleTapped($0) }
        waitForAccess()
        #if DEBUG
        if let path = ProcessInfo.processInfo.environment["TUCK_SNAPSHOT"] {
            Snapshot.write(model: model, to: URL(filePath: path))
            NSApp.terminate(nil)
        }
        if let path = ProcessInfo.processInfo.environment["TUCK_SELFTEST"] {
            Task { await SelfTest.run(store: store, panel: panel, folder: URL(filePath: path)) }
        }
        #endif
    }

    /// Opening the app again from Finder or Spotlight shows the panel.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        panel.open()
        return false
    }

    // MARK: Accessibility

    /// Key monitors installed before access is granted stay silent, so start them once it is.
    private func waitForAccess() {
        model.needsAccess = !AXIsProcessTrusted()
        guard model.needsAccess else { return shift.start() }
        panel.open()
        Task {
            while !AXIsProcessTrusted() { try? await Task.sleep(for: .seconds(1)) }
            model.needsAccess = false
            shift.start()
        }
    }

    // MARK: Capture

    private func doubleTapped(_ side: ShiftSide) {
        if panel.isOpen { return panel.close() }
        if side == .right { return panel.open() }
        guard !isCapturing else { return }
        isCapturing = true
        Task {
            defer { isCapturing = false }
            switch await Selection.read() {
            case let .text(text, source):
                switch store.add(text, source: source) {
                case .added: toast.show("Saved from \(source.app)")
                case .alreadySaved: toast.show("Already saved, moved to the top")
                case nil: panel.open()
                }
                if let problem = store.problem { toast.show(problem) }
            case .nothing: panel.open()
            case .secure: toast.show("Password fields are never saved")
            }
        }
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    /// The panel never takes over the active app, so closing it puts the cursor back where it was.
    private func paste(_ text: String) {
        copy(text)
        panel.close()
        guard AXIsProcessTrusted() else { return toast.show("Copied") }
        Task {
            try? await Task.sleep(for: .milliseconds(60))
            Keystroke.command(.v)
        }
    }

    // MARK: Menus

    private func installStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = PocketGlyph.menuBarImage()
        item.button?.setAccessibilityLabel("Tuck")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(entry("Open Tuck", #selector(openPanel)))
        let copyAll = entry("Copy All Open Items", #selector(copyAllOpen))
        copyAll.isEnabled = store.items.contains { !$0.isDone }
        menu.autoenablesItems = false
        menu.addItem(copyAll)
        menu.addItem(.separator())
        let login = entry("Open at Login", #selector(toggleLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(entry("Show Saved Files", #selector(showFiles)))
        menu.addItem(.separator())
        menu.addItem(entry("Quit Tuck", #selector(quit)))
    }

    private func entry(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func openPanel() { panel.open() }
    @objc private func copyAllOpen() {
        copy(Formatter.prompt(store.items.filter { !$0.isDone }))
        toast.show("Copied all open items")
    }
    @objc private func showFiles() {
        try? FileManager.default.createDirectory(at: store.folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(store.folder)
    }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func toggleLogin() {
        do {
            let service = SMAppService.mainApp
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {
            toast.show("Couldn't change Open at Login: \(error.localizedDescription)")
        }
    }

    /// Without an Edit menu, Command-V, A, X and Z do nothing in the panel's text field.
    private func editMenu() -> NSMenu {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let main = NSMenu()
        for menu in [NSMenu(title: "Tuck"), edit] {
            let holder = NSMenuItem()
            holder.submenu = menu
            main.addItem(holder)
        }
        return main
    }
}
