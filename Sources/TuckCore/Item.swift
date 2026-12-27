import Foundation

public struct Source: Codable, Equatable, Sendable {
    public var app: String
    public var title: String?
    public var url: String?

    public init(app: String, title: String? = nil, url: String? = nil) {
        self.app = app
        self.title = title
        self.url = url
    }
}

public struct Item: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var text: String
    public var savedAt: Date
    public var doneAt: Date?
    /// Nil for notes typed into the panel.
    public var source: Source?

    public var isDone: Bool { doneAt != nil }

    public init(id: UUID = UUID(), text: String, savedAt: Date, doneAt: Date? = nil, source: Source? = nil) {
        self.id = id
        self.text = text
        self.savedAt = savedAt
        self.doneAt = doneAt
        self.source = source
    }

    /// Every word of the query must appear in the text or its source.
    public func matches(_ query: String) -> Bool {
        let haystack = [text, source?.app, source?.title, source?.url].compactMap(\.self).joined(separator: "\n")
        let folded = Self.fold(haystack)
        return query.split(whereSeparator: \.isWhitespace).allSatisfy { folded.contains(Self.fold(String($0))) }
    }

    /// Ignores case and accents, and the Arabic spellings people type interchangeably (أ إ آ ا, ى ي, ة ه).
    private static func fold(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        for scalar in text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil).unicodeScalars {
            switch scalar {
            case "\u{0622}", "\u{0623}", "\u{0625}", "\u{0671}": out.append("\u{0627}")
            case "\u{0649}": out.append("\u{064A}")
            case "\u{0629}": out.append("\u{0647}")
            // Vowel marks, tatweel and invisible direction marks
            case "\u{064B}"..."\u{065F}", "\u{0640}", "\u{200E}", "\u{200F}", "\u{2066}"..."\u{2069}": continue
            default: out.append(scalar)
            }
        }
        return String(out)
    }
}
