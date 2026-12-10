import VGraph

/// Text inside DOT's quotes, where a bare id could be a keyword and a backslash
/// starts an escape of Graphviz's own (`\N` is the node's name).
enum DotText {
    static func quoted(_ text: String) -> String {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        return "\"" + lines.map { StringEscaping.escape(String($0)) }.joined(separator: "\\n") + "\""
    }

    /// Graphviz hands a label's text back still escaped, but for its quotes.
    static func plain(_ label: String) -> String {
        var result = ""
        var escaped = false
        for character in label {
            if escaped {
                result.append(character == "n" ? "\n" : character)
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else {
                result.append(character)
            }
        }
        return result
    }
}
