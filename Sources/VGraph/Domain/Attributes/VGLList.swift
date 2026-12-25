/// A list value as VGL writes it: `(open "x", dismissed "y" because "z")`. The store
/// keeps the same text, so this is its one reader and one writer (ADR-0044).
public struct VGLList: Hashable, Sendable {
    public indirect enum Word: Hashable, Sendable {
        case name(String)
        case text(String)
        case nested([Word])
    }

    public let entries: [[Word]]

    public init(_ entries: [[Word]]) {
        self.entries = entries
    }

    public var asString: String { "(" + entries.map(Self.written).joined(separator: ", ") + ")" }

    /// Several entries take a line each, or a review would be one unreadable line.
    public func laidOut(indentation: String) -> String {
        guard entries.count > 1 else { return asString }
        let lines = entries.map { "\(indentation)\t\(Self.written($0))" }
        return "(\n\(lines.joined(separator: ",\n"))\n\(indentation))"
    }

    static func written(_ words: [Word]) -> String {
        words.map { word in
            switch word {
            case .name(let name): return name
            case .text(let text): return "\"\(StringEscaping.escape(text))\""
            case .nested(let inner): return "(\(written(inner)))"
            }
        }.joined(separator: " ")
    }

    /// Nil where `text` is not a list.
    public init?(_ text: String) {
        var reader = ListReader(text)
        guard let entries = reader.list() else { return nil }
        self.entries = entries
    }
}

private struct ListReader {
    private let characters: [Character]
    private var position = 0

    init(_ text: String) { characters = Array(text) }

    mutating func list() -> [[VGLList.Word]]? {
        guard take("(") else { return nil }
        var entries: [[VGLList.Word]] = []
        while !take(")") {
            guard let entry = words(), !entry.isEmpty else { return nil }
            entries.append(entry)
            guard take(",") || next == ")" else { return nil }
        }
        return next == nil ? entries : nil
    }

    private mutating func words() -> [VGLList.Word]? {
        var words: [VGLList.Word] = []
        while let character = next, character != ",", character != ")" {
            if take("(") {
                guard let inner = self.words(), !inner.isEmpty, take(")") else { return nil }
                words.append(.nested(inner))
            } else if character == "\"" {
                guard let text = quoted() else { return nil }
                words.append(.text(text))
            } else {
                guard let name = name() else { return nil }
                words.append(.name(name))
            }
        }
        return words
    }

    private var next: Character? {
        mutating get {
            while position < characters.count, characters[position].isWhitespace { position += 1 }
            return position < characters.count ? characters[position] : nil
        }
    }

    private mutating func take(_ character: Character) -> Bool {
        guard next == character else { return false }
        position += 1
        return true
    }

    private mutating func quoted() -> String? {
        position += 1
        let start = position
        while position < characters.count, characters[position] != "\"" {
            position += characters[position] == "\\" ? 2 : 1
        }
        guard position < characters.count else { return nil }
        position += 1
        return StringEscaping.unescape(String(characters[start..<position - 1]))
    }

    private static func isInName(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || character == "_" || character == "." || character == "-"
    }

    private mutating func name() -> String? {
        let start = position
        while position < characters.count, Self.isInName(characters[position]) { position += 1 }
        return position > start ? String(characters[start..<position]) : nil
    }
}
