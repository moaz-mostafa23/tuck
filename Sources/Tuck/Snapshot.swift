#if DEBUG
import AppKit
import SwiftUI

/// Debug builds only: draws the panel to PNG files in both appearances, without screen recording access.
enum Snapshot {
    static func write(model: PanelModel, to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (name, appearance) in [("dark", NSAppearance.Name.darkAqua), ("light", .aqua)] {
            model.willOpen()
            render(model, appearance, folder.appending(path: "\(name)-list.png"))
            let shown = model.shown
            if shown.count > 1 { model.highlight(shown[1].id) }
            render(model, appearance, folder.appending(path: "\(name)-highlight.png"))
        }
        model.willOpen()
        model.query = "zzz"
        render(model, .darkAqua, folder.appending(path: "dark-nomatch.png"))
        model.willOpen()
        model.needsAccess = true
        render(model, .aqua, folder.appending(path: "light-access.png"))
    }

    private static func render(_ model: PanelModel, _ appearance: NSAppearance.Name, _ file: URL) {
        let view = NSHostingView(rootView: PanelView(model: model))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: PanelController.size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: appearance)
        window.backgroundColor = .clear
        window.contentView = view
        RunLoop.main.run(until: .now + 0.4)
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        try? bitmap.representation(using: .png, properties: [:])?.write(to: file)
    }
}
#endif
