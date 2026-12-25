/// The "in order to … we must …" notations have none yet (Vithanco/VGraph#170).
public enum SentenceForm: Sendable {
    case ifThen
}

extension VGraph {
    public func sentence(of logicalEdge: LogicalEdge) -> String? {
        guard let form = Notations.compiledEntry(of: self)?.sentenceForm, canBeSpoken(logicalEdge) else { return nil }
        switch form {
        case .ifThen: return "If \(spoken(ReviewedWording.words(logicalEdge.operand, in: self))), then \(clause(logicalEdge.result))."
        }
    }

    /// No cause leads to an Annotation.
    func canBeSpoken(_ logicalEdge: LogicalEdge) -> Bool {
        let boxes = logicalEdge.operand.boxes
        return !boxes.isEmpty && !(boxes + [logicalEdge.result]).contains(where: isAnnotation)
    }

    func clause(_ node: Node) -> String { quoted(wording(of: node)) }

    func wording(of node: Node) -> String { asWording(name(of: node)) }

    func isAnnotation(_ node: Node) -> Bool {
        (try? nodeType(for: node)).map { Notations.Annotation.NodeTypes.all.contains($0) } ?? false
    }
}

/// Many authors end a box with a full stop, which would cut a sentence short.
func asWording(_ text: String) -> String {
    var wording = text.split { $0 == "\n" || $0 == "\r\n" }.map(String.init).joined(separator: " ").trimmingWhitespace()
    while wording.hasSuffix(".") { wording.removeLast() }
    return wording
}

private func spoken(_ words: [VGLList.Word]) -> String {
    words.map { word in
        switch word {
        case .name(let name): return name
        case .text(let text): return quoted(text)
        case .nested(let inner): return "(\(spoken(inner)))"
        }
    }.joined(separator: " ")
}

/// Quoted, since the text is the author's and may hold an "and" or a "then".
private func quoted(_ wording: String) -> String {
    "\"" + String(wording.map { $0 == "\"" ? "'" : $0 }) + "\""
}
