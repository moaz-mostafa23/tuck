import AppKit
import TuckCore
import Testing
@testable import Tuck

@Suite struct PanelKeyboardTests {
    let model: PanelModel
    let log = Log()

    final class Log { var pasted: [String] = [], copied: [String] = [], closed = 0 }

    init() {
        let store = Store(folder: FileManager.default.temporaryDirectory.appending(path: "tuck-\(UUID())"))
        for text in ["three", "two", "one"] { store.add(text) }
        model = PanelModel(store: store)
        let log = log
        model.paste = { log.pasted.append($0) }
        model.copy = { log.copied.append($0) }
        model.close = { log.closed += 1 }
        model.willOpen()
    }

    enum Key: UInt16 { case enter = 36, tab = 48, delete = 51, escape = 53, down = 125, up = 126, z = 6, c = 8, d = 2, e = 14 }

    @discardableResult
    func press(_ key: Key, _ modifiers: NSEvent.ModifierFlags = []) -> Bool {
        // Real arrow keys also carry these two flags.
        let extra: NSEvent.ModifierFlags = [.down, .up].contains(key) ? [.function, .numericPad] : []
        return model.handle(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers.union(extra), timestamp: 0, windowNumber: 0,
            context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: key.rawValue
        )!)
    }

    var texts: [String] { model.shown.map(\.text) }

    @Test func enterPastesTheHighlightedItem() {
        press(.down); press(.down); press(.enter)
        #expect(log.pasted == ["two"])
    }

    @Test func shiftArrowBundlesSeveral() {
        press(.down); press(.down, .shift); press(.enter)
        #expect(log.pasted == ["one\n\ntwo"])
    }

    @Test func enterWithNothingHighlightedSavesTheNote() {
        model.query = "new note"
        press(.enter)
        #expect(texts == ["new note", "one", "two", "three"])
        #expect(model.query.isEmpty && log.pasted.isEmpty)
    }

    @Test func enterOnAnEmptyFieldDoesNothing() {
        press(.enter)
        #expect(texts.count == 3 && log.pasted.isEmpty)
    }

    @Test func doneMovesToTheNextRowAndTabShowsIt() {
        press(.down); press(.d, .command)
        #expect(texts == ["two", "three"])
        #expect(model.highlighted.map(\.text) == ["two"])
        press(.tab)
        #expect(texts == ["one"])
        press(.down); press(.d, .command); press(.tab)
        #expect(texts == ["one", "two", "three"])
    }

    @Test func deleteAndUndo() {
        press(.down); press(.down, .shift); press(.delete, .command)
        #expect(texts == ["three"])
        press(.z, .command)
        #expect(texts == ["one", "two", "three"])
    }

    @Test func editKeepsTheListAndSaves() {
        press(.down); press(.e, .command)
        #expect(model.query == "one" && texts.count == 3)
        model.query = "one, edited"
        press(.enter)
        #expect(texts == ["one, edited", "two", "three"])
        #expect(model.query.isEmpty && log.pasted.isEmpty)
    }

    @Test func escapeClearsTheSearchBeforeClosing() {
        model.query = "tw"
        #expect(texts == ["two"])
        press(.escape)
        #expect(texts.count == 3 && log.closed == 0)
        press(.escape)
        #expect(log.closed == 1)
    }

    @Test func upFromTheFirstRowReturnsToTheField() {
        press(.down); press(.up)
        #expect(model.highlighted.isEmpty)
    }

    @Test func copyClosesAndPlainKeysReachTheField() {
        #expect(!press(.c, .command))
        press(.down)
        #expect(press(.c, .command))
        #expect(log.copied == ["one"] && log.closed == 1)
        #expect(!press(.d))
    }
}
