// Named quality check resolution for dynamic notations.
// Users reference checks by name in vnotation blocks; this registry
// maps those names to compiled QualityCheck closures.

/// Example: `"nodeCountRange(Battle, 1, 20)"` → name="nodeCountRange", params=["Battle","1","20"]
public struct QualityCheckSpec: VProtocol {
    public let name: String
    public let params: [String]

    public init(name: String, params: [String] = []) {
        self.name = name
        self.params = params
    }

    /// At most one edge between two nodes in the same direction.
    public static let noParallelEdges = QualityCheckSpec(name: "noParallelEdges")
    public static let junctorsJoinSeveral = QualityCheckSpec(name: "junctorsJoinSeveral")
    public static let nodesHaveText = QualityCheckSpec(name: "nodesHaveText")
    public static let noRepeatedText = QualityCheckSpec(name: "noRepeatedText")

    /// e.g. `"nodeCountRange(Battle, 1, 20)"` or `"treeStructure"`
    public var specString: String {
        if params.isEmpty { return name }
        return "\(name)(\(params.joined(separator: ", ")))"
    }

    /// Parse a spec string like `"nodeCountRange(Battle, 1, 20)"` or `"treeStructure"`.
    public static func parse(_ text: String) -> QualityCheckSpec {
        let trimmed = text.trimmingWhitespace()
        guard let parenStart = trimmed.firstIndex(of: "("),
            let parenEnd = trimmed.lastIndex(of: ")"),
            parenStart < parenEnd
        else {
            return QualityCheckSpec(name: trimmed)
        }
        let name = String(trimmed[trimmed.startIndex..<parenStart])
        let params = trimmed[trimmed.index(after: parenStart)..<parenEnd].split(separator: ",").map {
            String($0).trimmingWhitespace()
        }
        return QualityCheckSpec(name: name, params: params)
    }
}

public enum QualityCheckRegistry {

    private typealias Make = (QualityCheckSpec) throws(VError) -> QualityCheck

    /// One list for dispatch and for the names an unknown one is told about, so the
    /// two cannot drift.
    private static var checks: [(name: String, make: Make)] {
        [
            ("treeStructure", { _ in treeStructure }),
            alwaysRun(GenericQualityChecks.disconnectedNodesCheck),
            ("noParallelEdges", { _ in noParallelEdges }),
            ("junctorsJoinSeveral", { _ in junctorsJoinSeveral }),
            ("nodesHaveText", { _ in nodesHaveText }),
            ("noRepeatedText", { _ in noRepeatedText }),
            alwaysRun(GenericQualityChecks.redundantJunctorCheck),
            (
                "exactlyOne",
                { (spec: QualityCheckSpec) throws(VError) -> QualityCheck in
                    guard let nodeTypeName = spec.params.first, spec.params.count == 1 else {
                        throw VError.parsingError(
                            "qualityCheck 'exactlyOne' requires exactly 1 parameter: exactlyOne(NodeTypeName)")
                    }
                    return exactlyOneCheck(nodeTypeName: nodeTypeName)
                }
            ),
            (
                "nodeCountRange",
                { (spec: QualityCheckSpec) throws(VError) -> QualityCheck in
                    guard spec.params.count == 3, let min = Int(spec.params[1]), let max = Int(spec.params[2]) else {
                        throw VError.parsingError(
                            "qualityCheck 'nodeCountRange' requires 3 parameters: nodeCountRange(NodeTypeName, min, max)")
                    }
                    return nodeCountRangeCheck(nodeTypeName: spec.params[0], min: min, max: max)
                }
            ),
            (
                "labelLength",
                { (spec: QualityCheckSpec) throws(VError) -> QualityCheck in
                    guard spec.params.count == 1, let maxWords = Int(spec.params[0]) else {
                        throw VError.parsingError("qualityCheck 'labelLength' requires 1 parameter: labelLength(maxWords)")
                    }
                    return labelLengthCheck(maxWords: maxWords)
                }
            ),
        ]
    }

    private static func alwaysRun(_ check: QualityCheck) -> (name: String, make: Make) {
        (check.name, { _ in check })
    }

    /// Every name a `qualityCheck:` may give.
    public static var names: [String] { checks.map { $0.name } }

    public static func resolve(_ spec: QualityCheckSpec) throws(VError) -> QualityCheck {
        guard let check = checks.first(where: { $0.name == spec.name }) else {
            throw VError.parsingError(
                "Unknown quality check '\(spec.name)'. Available: \(checks.map { $0.name }.joined(separator: ", "))")
        }
        return try check.make(spec)
    }

    // MARK: - Check implementations

    static var treeStructure: QualityCheck {
        QualityCheck(
            "treeStructure", rule: "The diagram is a tree: every node has at most one parent.",
            findings: treeStructureCheck)
    }

    static var noParallelEdges: QualityCheck {
        QualityCheck(
            "noParallelEdges", rule: "Two nodes are joined at most once in each direction.",
            findings: noParallelEdgesCheck)
    }

    static var junctorsJoinSeveral: QualityCheck {
        QualityCheck("junctorsJoinSeveral", rule: "Every junctor joins at least two nodes.") { graph in
            let resultEnd = graph.resultEnd
            let topology = GraphTopology(edges: graph.edges)
            return graph.nodes.compactMap { (node) -> MessageWithSeverity? in
                let connective = graph.connective(of: node)
                guard connective != .none else { return nil }
                let joined = resultEnd == .head ? topology.incomingEdges(of: node) : topology.outgoingEdges(of: node)
                guard joined.count < 2 else { return nil }
                return MessageWithSeverity(
                    message: "\(connective.readableName) \"\(node.description)\" joins \(joined.isEmpty ? "nothing" : "only one node")"
                        + " — a node is missing, or a direct edge would do",
                    severity: .warning, target: .node(node.description))
            }
        }
    }

    /// Loading gives a node without text its id as text, so that counts as none.
    static var nodesHaveText: QualityCheck {
        QualityCheck("nodesHaveText", rule: "Every node except a junctor has a text of its own, not only its id.") { graph in
            textByNode(graph).filter { $0.text.isEmpty || $0.text == $0.node.description }.map { node, _ in
                MessageWithSeverity(
                    message: "Node \"\(node.description)\" has no text of its own", severity: .warning, target: .node(node.description))
            }
        }
    }

    static var noRepeatedText: QualityCheck {
        QualityCheck("noRepeatedText", rule: "No two nodes have the same text.") { graph in
            var seen: Set<String> = []
            return textByNode(graph).filter { !$0.text.isEmpty && !seen.insert($0.text).inserted }.map { node, text in
                MessageWithSeverity(
                    message: "\"\(text)\" is the text of more than one node — join them, or say how they differ",
                    severity: .warning, target: .node(node.description))
            }
        }
    }

    /// In declaration order, so the later of two alike is the one reported.
    private static func textByNode(_ graph: VGraph) -> [(node: Node, text: String)] {
        graph.inDeclarationOrder(graph.nodes).filter { graph.connective(of: $0) == .none }.map { node in
            (node, ((try? graph.get(node: node, attribute: Attributes.Node.label)) ?? "").trimmingWhitespace())
        }
    }

    /// Counts parents, not edges: one parent drawn twice is `noParallelEdges`' finding.
    static func treeStructureCheck(_ graph: VGraph) -> [MessageWithSeverity] {
        let topology = GraphTopology(edges: graph.edges)
        return graph.nodes.compactMap { node in
            let incomingCount = Set(topology.incomingEdges(of: node).map { $0.from }).count
            guard incomingCount > 1 else { return nil }
            let typeName = ((try? graph.nodeType(for: node))?.id.description) ?? "Node"
            return MessageWithSeverity(
                message:
                    "\(typeName) \"\(graph.name(of: node))\" has \(incomingCount) parent nodes (tree structure expects at most 1)",
                severity: .warning,
                target: .node(node.description)
            )
        }
    }

    /// A [[Quality check]] rather than a [[Bound]] because it counts
    /// across every edge type at once, which a bound declared on one edge type
    /// cannot (ADR-0011).
    static func noParallelEdgesCheck(_ graph: VGraph) -> [MessageWithSeverity] {
        var seen: Set<String> = []
        var messages: [MessageWithSeverity] = []
        for edge in graph.edges {
            let pair = "\(edge.from.description)\u{1}\(edge.to.description)"
            guard seen.contains(pair) else {
                seen.insert(pair)
                continue
            }
            messages.append(
                MessageWithSeverity(
                    message:
                        "\"\(graph.name(of: edge.from))\" → \"\(graph.name(of: edge.to))\" "
                        + "is drawn more than once — at most one edge between two nodes",
                    severity: .error,
                    target: .edge(from: edge.from.description, to: edge.to.description)))
        }
        return messages
    }

    /// Error if the count of nodes with the given type name is not exactly 1. `diagram` is
    /// what the notation calls one of its diagrams.
    static func exactlyOneCheck(nodeTypeName: String, in diagram: String = "diagram") -> QualityCheck {
        let rule = "\(withArticle(diagram, capitalised: true)) has exactly one \(inWords(nodeTypeName))."
        return QualityCheck("exactlyOne", rule: rule) { graph in
            let count = nodeCount(ofTypeNamed: nodeTypeName, in: graph)
            if count == 0 {
                return [
                    MessageWithSeverity(
                        message: "Expected exactly 1 \(nodeTypeName) node but found none",
                        severity: .error
                    )
                ]
            } else if count > 1 {
                return [
                    MessageWithSeverity(
                        message: "Expected exactly 1 \(nodeTypeName) node but found \(count)",
                        severity: .error
                    )
                ]
            }
            return []
        }
    }

    /// Warns if the count of nodes with the given type name is outside [min, max].
    static func nodeCountRangeCheck(nodeTypeName: String, min: Int, max: Int) -> QualityCheck {
        let rule = "A diagram has \(rangeInWords(min, max)) \(inWords(nodeTypeName)) nodes."
        return QualityCheck("nodeCountRange", rule: rule) { graph in
            let count = nodeCount(ofTypeNamed: nodeTypeName, in: graph)
            if count < min || count > max {
                return [
                    MessageWithSeverity(
                        message: "\(nodeTypeName) count is \(count) (recommended: \(min)-\(max))",
                        severity: .warning
                    )
                ]
            }
            return []
        }
    }

    private static func nodeCount(ofTypeNamed name: String, in graph: VGraph) -> Int {
        graph.nodes(ofType: NodeType(rawValue: name)).count
    }

    /// Warns if any label among `nodes` has more than maxWords words; `noun` names them in the rule.
    static func labelLengthCheck(
        maxWords: Int, of noun: String = "node", among nodes: @escaping (VGraph) -> [Node] = { $0.nodes }
    ) -> QualityCheck {
        let rule = "Every \(noun)'s label has at most \(numberInWords(maxWords)) \(maxWords == 1 ? "word" : "words")."
        return QualityCheck("labelLength", rule: rule) { graph in
            nodes(graph).compactMap { node in
                guard let label: String = try? graph.get(node: node, attribute: Attributes.Node.label) else { return nil }
                let wordCount = label.split(separator: " ").count
                guard wordCount > maxWords else { return nil }
                return MessageWithSeverity(
                    message: "Node \"\(label)\" has \(wordCount) words (recommended: \(maxWords) or fewer)",
                    severity: .warning,
                    target: .node(node.description)
                )
            }
        }
    }
}
