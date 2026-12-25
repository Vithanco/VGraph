/// The wording a person last looked at: `(if "A" and "B", then "C")` for a
/// [[Logical edge]], `("C", from "A" and "B")` for a box and what leads into it.
public struct ReviewedWording: AttributeType {
    let list: VGLList

    static let never = ReviewedWording(list: VGLList([]))

    public static let typeName: String = "ReviewedWording"
    public static let isList = true

    public var asString: String { list.asString }

    public static func fromString(_ string: String) throws(VError) -> ReviewedWording {
        guard let list = VGLList(string) else { throw .conversionError(from: string, to: typeName) }
        return ReviewedWording(list: list)
    }

    init(list: VGLList) { self.list = list }

    init(of logicalEdge: LogicalEdge, in graph: VGraph) {
        list = VGLList([
            [.name("if")] + Self.words(logicalEdge.operand, in: graph), [.name("then"), .text(graph.wording(of: logicalEdge.result))],
        ])
    }

    init(of box: Node, causes: [LogicalEdge], in graph: VGraph) {
        list = VGLList([[.text(graph.wording(of: box))]] + causes.map { [.name("from")] + Self.words($0.operand, in: graph) })
    }

    /// A junctor inside another is bracketed, or "A and B or C" could mean either.
    static func words(_ operand: LogicalOperand, in graph: VGraph) -> [VGLList.Word] {
        switch operand {
        case .box(let node): return [.text(graph.wording(of: node))]
        case .all(let operands): return joined(operands, "and", in: graph)
        case .any(let operands): return joined(operands, "or", in: graph)
        }
    }

    private static func joined(_ operands: [LogicalOperand], _ connective: String, in graph: VGraph) -> [VGLList.Word] {
        let parts = operands.map { words($0, in: graph) }
        guard parts.count > 1 else { return parts.first ?? [] }
        return Array(parts.map { $0.count > 1 ? [.nested($0)] : $0 }.joined(separator: [.name(connective)]))
    }

    public func saysTheSame(as other: ReviewedWording) -> Bool {
        Self.normalised(list) == Self.normalised(other.list)
    }

    private static func normalised(_ list: VGLList) -> [[VGLList.Word]] {
        let entries = list.entries.map(normalised)
        let isCause = { (entry: [VGLList.Word]) in entry.first == .name("from") }
        return entries.filter { !isCause($0) } + sorted(entries.filter(isCause))
    }

    private static func normalised(_ words: [VGLList.Word]) -> [VGLList.Word] {
        let leading = Array(words.prefix { [.name("if"), .name("then"), .name("from")].contains($0) })
        let rest = words.dropFirst(leading.count).map { word -> VGLList.Word in
            switch word {
            case .name: return word
            case .text(let text): return .text(asWording(text))
            case .nested(let inner): return .nested(normalised(inner))
            }
        }
        for connective in [VGLList.Word.name("and"), .name("or")] {
            let others = rest.contains {
                guard case .name = $0 else { return false }
                return $0 != connective
            }
            guard !others, rest.contains(connective) else { continue }
            let operands = rest.split(separator: connective).map(Array.init)
            return leading + Array(sorted(operands).joined(separator: [connective]))
        }
        return leading + rest
    }

    private static func sorted(_ entries: [[VGLList.Word]]) -> [[VGLList.Word]] {
        entries.sorted { VGLList.written($0) < VGLList.written($1) }
    }
}
