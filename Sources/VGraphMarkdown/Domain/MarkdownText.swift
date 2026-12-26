import VGraph

enum MarkdownText {
    /// A line break would end the list item or heading the text stands in.
    static func escaped(_ text: String) -> String {
        var result = ""
        for index in text.indices {
            let character = text[index]
            if character.isNewline {
                result.append(" ")
            } else {
                if "\\*_`<[#~".contains(character) || (character == "&" && startsEntity(text[text.index(after: index)...].first)) {
                    result.append("\\")
                }
                result.append(character)
            }
        }
        return result
    }

    private static func startsEntity(_ next: Character?) -> Bool {
        next.map { $0 == "#" || $0.isLetter } ?? false
    }

    static func text(_ runs: [Report.Run]) -> String {
        runs.map { run in
            switch run {
            case .plain(let text): return escaped(text)
            case .strong(let text): return "**\(escaped(text))**"
            case .link(let text, let url): return link(text, to: url)
            }
        }.joined()
    }

    static func link(_ text: String, to url: String) -> String {
        "[\(escaped(text).replacingOccurrences(of: "]", with: "\\]"))](<\(destination(url))>)"
    }

    private static func destination(_ url: String) -> String {
        url.reduce(into: "") { result, character in
            switch character {
            case "<": result.append("%3C")
            case ">": result.append("%3E")
            case "\\": result.append("%5C")
            case _ where character.isNewline: break
            default: result.append(character)
            }
        }
    }

    /// A table is split into cells before anything in them is read, links included.
    static func cell(_ runs: [Report.Run]) -> String {
        text(runs).replacingOccurrences(of: "|", with: "\\|")
    }

    /// At the start of a line a dash or `1.` begins a list, and leading spaces a code block.
    static func line(_ runs: [Report.Run]) -> String {
        let text = String(text(runs).drop { $0 == " " || $0 == "\t" })
        let digits = text.prefix { "0123456789".contains($0) }
        let rest = text.dropFirst(digits.count)
        guard let first = rest.first, (digits.isEmpty ? "-+>" : ".)").contains(first) else { return text }
        return digits + "\\" + rest
    }
}
