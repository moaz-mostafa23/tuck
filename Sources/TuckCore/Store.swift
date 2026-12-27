import Foundation
import Observation

/// Newest-first list of items, saved to `items.json` on every change and mirrored to `inbox.md`.
@MainActor @Observable
public final class Store {
    public enum AddResult: Equatable { case added, alreadySaved }

    public private(set) var items: [Item] = []
    /// Something the user needs to know about the file on disk.
    public private(set) var problem: String?

    @ObservationIgnored public let folder: URL
    @ObservationIgnored private var lastDeleted: [(index: Int, item: Item)] = []

    public var itemsFile: URL { folder.appending(path: "items.json") }
    public var inboxFile: URL { folder.appending(path: "inbox.md") }
    public var canUndoDelete: Bool { !lastDeleted.isEmpty }

    public init(folder: URL) {
        self.folder = folder
        load()
    }

    /// Saving text that is already open moves it to the top instead of adding a copy.
    @discardableResult
    public func add(_ text: String, source: Source? = nil, at date: Date = .now) -> AddResult? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if let index = items.firstIndex(where: { !$0.isDone && $0.text == text }) {
            var item = items.remove(at: index)
            item.savedAt = date
            if let source { item.source = source }
            items.insert(item, at: 0)
            save()
            return .alreadySaved
        }
        items.insert(Item(text: text, savedAt: date, source: source), at: 0)
        save()
        return .added
    }

    public func update(_ id: Item.ID, text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].text = text
        save()
    }

    public func setDone(_ ids: Set<Item.ID>, _ done: Bool, at date: Date = .now) {
        for index in items.indices where ids.contains(items[index].id) {
            items[index].doneAt = done ? date : nil
        }
        save()
    }

    public func delete(_ ids: Set<Item.ID>) {
        let removed = items.enumerated().filter { ids.contains($0.element.id) }.map { (index: $0.offset, item: $0.element) }
        guard !removed.isEmpty else { return }
        lastDeleted = removed
        items.removeAll { ids.contains($0.id) }
        save()
    }

    public func undoDelete() {
        for entry in lastDeleted { items.insert(entry.item, at: min(entry.index, items.count)) }
        lastDeleted = []
        save()
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: itemsFile.path) else { return }
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            items = try decoder.decode([Item].self, from: Data(contentsOf: itemsFile))
        } catch {
            // Move the file aside so the next save can't overwrite what is in it.
            let aside = folder.appending(path: "items.unreadable-\(Int(Date.now.timeIntervalSince1970)).json")
            do {
                try FileManager.default.moveItem(at: itemsFile, to: aside)
                problem = "Couldn't read your saved items. The file is kept as \(aside.lastPathComponent)."
            } catch {
                problem = "Couldn't read \(itemsFile.path): \(error.localizedDescription)"
            }
        }
    }

    private func save() {
        do {
            let files = FileManager.default
            try files.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try encoder.encode(items).write(to: itemsFile, options: .atomic)
            try Data(Formatter.inbox(items).utf8).write(to: inboxFile, options: .atomic)
            for file in [itemsFile, inboxFile] {
                try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
            }
            problem = nil
        } catch {
            problem = "Couldn't save: \(error.localizedDescription)"
        }
    }
}
