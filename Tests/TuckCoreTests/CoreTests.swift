import Foundation
import Testing
@testable import TuckCore

@Suite struct DoubleTapTests {
    enum Step { case tap(ShiftSide, TimeInterval, hold: TimeInterval = 0.05), otherKey }

    /// Whether each tap in the sequence completed a double tap.
    func fired(_ steps: [Step]) -> [Bool] {
        var detector = DoubleTapDetector()
        return steps.compactMap { step in
            switch step {
            case .otherKey:
                detector.interrupt()
                return nil
            case let .tap(side, start, hold):
                detector.shiftDown(side, at: start)
                return detector.shiftUp(side, at: start + hold)
            }
        }
    }

    @Test func twoQuickTapsFireOnSecondRelease() {
        #expect(fired([.tap(.left, 0), .tap(.left, 0.2)]) == [false, true])
        #expect(fired([.tap(.right, 0), .tap(.right, 0.2)]) == [false, true])
    }

    @Test func thirdTapStartsOver() {
        #expect(fired([.tap(.left, 0), .tap(.left, 0.2), .tap(.left, 0.4)]) == [false, true, false])
    }

    @Test func typingBetweenTapsCancels() {
        #expect(fired([.tap(.left, 0), .otherKey, .tap(.left, 0.2)]) == [false, false])
    }

    @Test func capitalLetterIsNotATap() {
        var detector = DoubleTapDetector()
        detector.shiftDown(.left, at: 0)
        detector.interrupt()
        let release = detector.shiftUp(.left, at: 0.1)
        detector.shiftDown(.left, at: 0.2)
        let next = detector.shiftUp(.left, at: 0.25)
        #expect(!release && !next)
    }

    @Test func slowTapsMixedSidesAndHoldsDoNotFire() {
        #expect(fired([.tap(.left, 0), .tap(.left, 0.6)]) == [false, false])
        #expect(fired([.tap(.left, 0), .tap(.right, 0.2)]) == [false, false])
        #expect(fired([.tap(.left, 0), .tap(.left, 0.2, hold: 0.8)]) == [false, false])
    }
}

@MainActor @Suite struct StoreTests {
    let folder = FileManager.default.temporaryDirectory.appending(path: "tuck-\(UUID())")

    @Test func survivesReload() {
        let store = Store(folder: folder)
        store.add("  fix the header\n", source: Source(app: "Chrome", title: "PR", url: "https://example.com/a"))
        store.add("راجع التذكرة")
        let reloaded = Store(folder: folder)
        #expect(reloaded.items.map(\.text) == ["راجع التذكرة", "fix the header"])
        #expect(reloaded.items[1].source?.url == "https://example.com/a")
        #expect(reloaded.problem == nil)
    }

    @Test func duplicateMovesToTopButDoneItemsDoNotBlock() {
        let store = Store(folder: folder)
        store.add("a"); store.add("b")
        #expect(store.add("a") == .alreadySaved)
        #expect(store.items.map(\.text) == ["a", "b"])
        store.setDone([store.items[0].id], true)
        #expect(store.add("a") == .added)
        #expect(store.items.count == 3)
    }

    @Test func blankTextIsIgnored() {
        let store = Store(folder: folder)
        #expect(store.add(" \n ") == nil)
        #expect(store.items.isEmpty)
    }

    @Test func undoRestoresOrder() {
        let store = Store(folder: folder)
        for text in ["d", "c", "b", "a"] { store.add(text) }
        store.delete([store.items[0].id, store.items[2].id])
        #expect(store.items.map(\.text) == ["b", "d"])
        store.undoDelete()
        #expect(store.items.map(\.text) == ["a", "b", "c", "d"])
        #expect(!store.canUndoDelete)
    }

    @Test func unreadableFileIsKept() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: folder.appending(path: "items.json"))
        let store = Store(folder: folder)
        #expect(store.problem != nil)
        store.add("new")
        let aside = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasPrefix("items.unreadable") }
        #expect(aside.count == 1)
        #expect(try String(contentsOf: folder.appending(path: aside[0]), encoding: .utf8) == "not json")
    }

    @Test func filesArePrivateAndInboxListsOnlyOpenItems() throws {
        let store = Store(folder: folder)
        store.add("finished"); store.setDone([store.items[0].id], true)
        store.add("line one\nline two")
        let inbox = try String(contentsOf: store.inboxFile, encoding: .utf8)
        #expect(inbox.contains("- [ ] line one\n  line two\n"))
        #expect(!inbox.contains("finished"))
        for file in [store.itemsFile, store.inboxFile] {
            let mode = try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int
            #expect(mode == 0o600)
        }
    }
}

@Suite struct TextTests {
    func item(_ text: String, _ source: Source? = nil) -> Item { Item(text: text, savedAt: .now, source: source) }

    @Test func direction() {
        #expect(TextDirection.isRightToLeft("  «جاهز» PR"))
        #expect(!TextDirection.isRightToLeft("PR جاهز"))
        #expect(!TextDirection.isRightToLeft("123 ..."))
    }

    @Test func searchMatchesAllWordsAndFoldsArabicSpelling() {
        let saved = item("Retry the webhook", Source(app: "Slack"))
        #expect(saved.matches("slack RETRY"))
        #expect(!saved.matches("slack deposit"))
        #expect(item("أرسل الإيصال").matches("ارسل الايصال"))
        #expect(item("محفظة المستثمر").matches("محفظه"))
        #expect(!item("محفظة المستثمر").matches("قرض"))
    }

    @Test func promptLabelsOnlyBundles() {
        let quote = item("text", Source(app: "Chrome", title: "Docs", url: "https://example.com"))
        #expect(Formatter.prompt([quote]) == "text")
        #expect(Formatter.prompt([quote, item("my note")]) == "From Chrome, \"Docs\" (https://example.com):\ntext\n\nmy note")
    }
}
