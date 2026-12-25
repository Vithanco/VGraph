/// What a [[Logical edge]] joins to its result, junctors included.
public indirect enum LogicalOperand: Hashable, Sendable {
    case box(Node)
    case all([LogicalOperand])
    case any([LogicalOperand])

    /// Every box in it, in the order written.
    public var boxes: [Node] {
        switch self {
        case .box(let node): return [node]
        case .all(let operands), .any(let operands): return operands.flatMap { $0.boxes }
        }
    }
}

/// A [[Logical edge]]: worked out from the drawing, never stored (ADR-0043).
public struct LogicalEdge: Hashable, Sendable {
    /// The one edge at the result, which stands for the whole and holds its attributes.
    public let edge: Edge.Id
    public let operand: LogicalOperand
    public let result: Node
    /// In the order met, walking away from the result.
    public let junctors: [Node]
    /// Every drawn edge it is made of, `edge` first.
    public let parts: [Edge.Id]
}

extension VGraph {
    /// In declaration order. An edge into a junctor makes none of its own.
    public var logicalEdges: [LogicalEdge] {
        let reading = LogicalReading(self)
        return reading.edges.filter { reading.connective(of: reading.result(of: $0)) == .none }.map { reading.logicalEdge(at: $0) }
    }

    /// Several for an edge into a junctor that has several results.
    public func logicalEdges(containing part: Edge.Id) -> [LogicalEdge] {
        logicalEdges.filter { $0.parts.contains(part) }
    }

    public func logicalEdges(into result: Node) -> [LogicalEdge] {
        logicalEdges.filter { $0.result == result }
    }

    public func connective(of node: Node) -> Connective {
        guard let type = try? nodeType(for: node) else { return .none }
        return (try? get(nodeType: type, attribute: Attributes.Node.connective)) ?? .none
    }
}

extension VGraph {
    public func get<T>(logicalEdge: LogicalEdge, attribute: TypedAttributeDefinition<T>) throws(VError) -> T {
        try get(edge: logicalEdge.edge, attribute: attribute)
    }

    public func get(logicalEdge: LogicalEdge, attribute: AttributeDefinition) throws(VError) -> String {
        try get(edge: logicalEdge.edge, attribute: attribute)
    }

    public func setting(logicalEdge: LogicalEdge, attribute: Attribute) throws(VError) -> VGraph {
        try setting(edge: logicalEdge.edge, attribute: attribute)
    }

    /// What is set on it, without what its edge type provides.
    public func ownAttributes(logicalEdge: LogicalEdge) -> AttributeContainer {
        ownAttributes(edge: logicalEdge.edge)
    }
}

extension VGraph {
    var resultEnd: ResultEnd { (try? get(attribute: Attributes.Group.resultEnd)) ?? .head }
}

private struct LogicalReading {
    let edges: [Edge]
    private let resultEnd: ResultEnd
    private let connectives: [Node: Connective]
    private let edgesByResult: [Node: [Edge]]

    init(_ graph: VGraph) {
        let resultEnd = graph.resultEnd
        self.resultEnd = resultEnd
        // A derived edge is drawing, not the model.
        edges = graph.inDeclarationOrder(graph.edges.filter { (try? graph.edgeType(for: $0))?.isDerived != true })
        connectives = Dictionary(graph.nodes.map { ($0, graph.connective(of: $0)) }, uniquingKeysWith: { first, _ in first })
        edgesByResult = Dictionary(grouping: edges) { resultEnd == .head ? $0.to : $0.from }
    }

    func result(of edge: Edge) -> Node { resultEnd == .head ? edge.to : edge.from }

    private func condition(of edge: Edge) -> Node { resultEnd == .head ? edge.from : edge.to }

    func connective(of node: Node) -> Connective { connectives[node] ?? .none }

    func logicalEdge(at edge: Edge) -> LogicalEdge {
        let walk = operand(at: condition(of: edge), within: [])
        return LogicalEdge(
            edge: edge.id, operand: walk.operand, result: result(of: edge),
            junctors: unique(walk.junctors), parts: unique([edge.id] + walk.parts))
    }

    /// `within` holds the junctors being read, so a ring of them ends.
    private func operand(at node: Node, within: Set<Node>) -> (operand: LogicalOperand, junctors: [Node], parts: [Edge.Id]) {
        let connective = connective(of: node)
        guard connective != .none else { return (.box(node), [], []) }

        let inner = within.union([node])
        let inputs = (edgesByResult[node] ?? []).filter { !inner.contains(condition(of: $0)) }
        let read = inputs.map { operand(at: condition(of: $0), within: inner) }
        let operands = read.map { $0.operand }
        return (
            connective == .and ? .all(operands) : .any(operands),
            [node] + read.flatMap { $0.junctors },
            inputs.map { $0.id } + read.flatMap { $0.parts }
        )
    }

    private func unique<Element: Hashable>(_ elements: [Element]) -> [Element] {
        var seen = Set<Element>()
        return elements.filter { seen.insert($0).inserted }
    }
}
