public indirect enum LogicalOperand: Hashable, Sendable {
    case box(Node)
    case all([LogicalOperand])
    case any([LogicalOperand])

    public var boxes: [Node] {
        switch self {
        case .box(let node): return [node]
        case .all(let operands), .any(let operands): return operands.flatMap { $0.boxes }
        }
    }
}

/// A [[Logical edge]]: worked out from the drawing, never stored (ADR-0043).
public struct LogicalEdge: Hashable, Sendable {
    /// The edge at the result. It holds the attributes of the whole.
    public let edge: Edge.Id
    public let operand: LogicalOperand
    public let result: Node
}

extension VGraph {
    public var logicalEdges: [LogicalEdge] {
        let reading = LogicalReading(self)
        return reading.edges.filter { !isJunctor($0.to) }.map {
            LogicalEdge(edge: $0.id, operand: reading.operand(at: $0.from), result: $0.to)
        }
    }

    public func get<T>(logicalEdge: LogicalEdge, attribute: TypedAttributeDefinition<T>) throws(VError) -> T {
        try get(edge: logicalEdge.edge, attribute: attribute)
    }

    public func setting(logicalEdge: LogicalEdge, attribute: Attribute) throws(VError) -> VGraph {
        try setting(edge: logicalEdge.edge, attribute: attribute)
    }
}

private struct LogicalReading {
    let edges: [Edge]
    private let graph: VGraph
    private let edgesByResult: [Node: [Edge]]

    init(_ graph: VGraph) {
        self.graph = graph
        // A derived edge is drawing, not the model.
        edges = graph.inDeclarationOrder(graph.edges.filter { (try? graph.edgeType(for: $0))?.isDerived != true })
        edgesByResult = Dictionary(grouping: edges) { $0.to }
    }

    /// `within` holds the junctors being read, so a ring of them ends.
    func operand(at node: Node, within: Set<Node> = []) -> LogicalOperand {
        guard let type = try? graph.nodeType(for: node), type.isJunctor else { return .box(node) }

        let inner = within.union([node])
        let operands = (edgesByResult[node] ?? []).filter { !inner.contains($0.from) }
            .map { operand(at: $0.from, within: inner) }.filter { !$0.boxes.isEmpty }
        return type.isAnd ? .all(operands) : .any(operands)
    }
}
