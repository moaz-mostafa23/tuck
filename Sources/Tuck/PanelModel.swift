import AppKit
import TuckCore
import Observation

@Observable
final class PanelModel {
    enum Shelf { case open, done }

    let store: Store
    var query = "" { didSet { if query != oldValue, editing == nil { clearHighlight() } } }
    private(set) var shelf = Shelf.open
    private(set) var editing: Item.ID?
    private(set) var cursor: Item.ID?
    private var anchor: Item.ID?
    var needsAccess = false
    /// Changes each time the panel opens, so the view can focus the field.
    private(set) var openCount = 0

    @ObservationIgnored var paste: (String) -> Void = { _ in }
    @ObservationIgnored var copy: (String) -> Void = { _ in }
    @ObservationIgnored var close: () -> Void = {}

    init(store: Store) { self.store = store }

    var shown: [Item] {
        let filter = editing == nil ? query : ""
        return store.items.filter { $0.isDone == (shelf == .done) && (filter.isEmpty || $0.matches(filter)) }
    }

    func count(_ shelf: Shelf) -> Int { store.items.count { $0.isDone == (shelf == .done) } }

    /// The highlighted run, from where Shift-arrow started to the cursor.
    var highlighted: [Item] {
        let shown = shown
        guard let end = shown.firstIndex(where: { $0.id == cursor }) else { return [] }
        let start = shown.firstIndex { $0.id == anchor } ?? end
        return Array(shown[min(start, end)...max(start, end)])
    }

    func willOpen() {
        query = ""
        editing = nil
        shelf = .open
        clearHighlight()
        openCount += 1
    }

    func highlight(_ id: Item.ID) {
        cursor = id
        anchor = id
    }

    func show(_ shelf: Shelf) {
        guard editing == nil else { return }
        self.shelf = shelf
        clearHighlight()
    }

    func toggleDone(_ items: [Item]) {
        moveHighlightOff(items)
        store.setDone(Set(items.map(\.id)), shelf == .open)
    }

    func pasteHighlighted() {
        let items = highlighted
        if !items.isEmpty { paste(Formatter.prompt(items)) }
    }

    // MARK: Keyboard

    /// Returns false for keys the text field should handle.
    func handle(_ event: NSEvent) -> Bool {
        let field = event.window?.firstResponder as? NSTextView
        if field?.hasMarkedText() == true { return false }
        let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])

        switch (event.keyCode, modifiers) {
        case (53, _): // Escape
            if editing != nil { stopEditing() } else if !query.isEmpty { query = "" } else { close() }
        case (36, []), (76, []): submit()
        case (36, .shift): field?.insertNewlineIgnoringFieldEditor(nil)
        case (125, []) where editing == nil: move(1, extend: false)
        case (126, []) where editing == nil: move(-1, extend: false)
        case (125, .shift) where editing == nil: move(1, extend: true)
        case (126, .shift) where editing == nil: move(-1, extend: true)
        case (48, []): show(shelf == .open ? .done : .open) // Tab
        case (8, .command) where (field?.selectedRange().length ?? 0) == 0 && !highlighted.isEmpty: // C
            copy(Formatter.prompt(highlighted))
            close()
        case (2, .command) where !highlighted.isEmpty: toggleDone(highlighted) // D
        case (14, .command) where highlighted.count == 1: startEditing(highlighted[0]) // E
        case (51, .command) where editing == nil && !highlighted.isEmpty: // Delete
            let items = highlighted
            moveHighlightOff(items)
            store.delete(Set(items.map(\.id)))
        case (6, .command) where query.isEmpty && store.canUndoDelete: store.undoDelete() // Z
        default: return false
        }
        return true
    }

    private func submit() {
        if let editing {
            store.update(editing, text: query)
            stopEditing()
        } else if !highlighted.isEmpty {
            pasteHighlighted()
        } else if store.add(query) != nil {
            shelf = .open
            query = ""
        }
    }

    private func startEditing(_ item: Item) {
        editing = item.id
        query = item.text
    }

    private func stopEditing() {
        query = ""
        editing = nil
    }

    private func move(_ step: Int, extend: Bool) {
        let shown = shown
        guard !shown.isEmpty else { return }
        guard let index = shown.firstIndex(where: { $0.id == cursor }) else {
            if step > 0 { highlight(shown[0].id) }
            return
        }
        // Up from the first row goes back to the field.
        if index + step < 0 { return extend ? () : clearHighlight() }
        let next = shown[min(index + step, shown.count - 1)].id
        cursor = next
        if !extend { anchor = next }
    }

    /// Keeps the keyboard in place when rows leave the list.
    private func moveHighlightOff(_ leaving: [Item]) {
        let ids = Set(leaving.map(\.id)), shown = shown
        guard let cursor, ids.contains(cursor), let last = shown.lastIndex(where: { ids.contains($0.id) }) else { return }
        let next = shown[(last + 1)...].first ?? shown[..<last].last { !ids.contains($0.id) }
        if let next { highlight(next.id) } else { clearHighlight() }
    }

    private func clearHighlight() {
        cursor = nil
        anchor = nil
    }
}
