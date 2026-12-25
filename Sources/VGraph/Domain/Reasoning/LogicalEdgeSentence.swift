/// How a notation's [[Logical edge]]s read aloud. The "in order to … we must …"
/// notations have none yet (Vithanco/VGraph#170).
public enum SentenceForm: Sendable {
    case ifThen
}

extension VGraph {
    /// The [[Logical edge]] read aloud: `If "A" and "B", then "C".` Nil without a
    /// cause to name, for an edge to an Annotation, which no cause leads to, and in
    /// a notation that has no wording yet.
    public func sentence(of logicalEdge: LogicalEdge) -> String? {
        let boxes = logicalEdge.operand.boxes
        guard let form = Notations.compiledEntry(of: self)?.sentenceForm, !boxes.isEmpty,
            !(boxes + [logicalEdge.result]).contains(where: isAnnotation)
        else { return nil }
        switch form {
        case .ifThen: return "If \(inWords(logicalEdge.operand)), then \(clause(logicalEdge.result))."
        }
    }

    /// A junctor inside another is bracketed, or "A and B or C" could mean either.
    private func inWords(_ operand: LogicalOperand, nested: Bool = false) -> String {
        switch operand {
        case .box(let node): return clause(node)
        case .all(let operands): return joined(operands, " and ", nested)
        case .any(let operands): return joined(operands, " or ", nested)
        }
    }

    private func joined(_ operands: [LogicalOperand], _ word: String, _ nested: Bool) -> String {
        let text = operands.filter { !$0.boxes.isEmpty }.map { inWords($0, nested: true) }.joined(separator: word)
        return nested && operands.count > 1 ? "(\(text))" : text
    }

    /// Quoted, since the text is the author's and may hold an "and" or a "then".
    func clause(_ node: Node) -> String {
        "\"" + String(wording(of: node).map { $0 == "\"" ? "'" : $0 }) + "\""
    }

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
