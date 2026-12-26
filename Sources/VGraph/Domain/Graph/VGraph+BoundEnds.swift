/// What a [[Bound]] counts an edge end against: a node, or the detailed node an
/// end on a gained pair stands in for (ADR-0032).
enum BoundElement: Hashable, Sendable {
    case node(Node)
    case detailedNode(Group)

    var id: String {
        switch self {
        case .node(let node): return node.description
        case .detailedNode(let group): return group.id.id
        }
    }
}

/// An edge with the elements its ends count for (ADR-0032).
struct CountedEdge {
    let edge: Edge
    let from: BoundElement
    let to: BoundElement

    var pair: String { "\(from.id)\u{1}\(to.id)" }

    func element(at end: VEdgeEnd) -> BoundElement {
        switch end {
        case .from: return from
        case .to: return to
        }
    }
}

extension VGraph {
    /// An end on its type's declared node type counts for itself. An end moved
    /// onto a detail counts for the enclosing detailed node of the declared type,
    /// so decomposing takes no edge out of any count.
    func boundElement(at end: Node, declared: NodeType) -> BoundElement {
        guard let type = try? nodeType(for: end), type != declared,
            let holder = groupAncestry(from: group(of: end)).first(where: { nodeType(of: $0) == declared })
        else { return .node(end) }
        return .detailedNode(holder)
    }

    func name(of element: BoundElement) -> String {
        switch element {
        case .node(let node): return name(of: node)
        case .detailedNode(let group): return name(of: group)
        }
    }

    func boundEnds(of edge: Edge, typed edgeType: EdgeType) -> (from: BoundElement, to: BoundElement) {
        (boundElement(at: edge.from, declared: edgeType.from), boundElement(at: edge.to, declared: edgeType.to))
    }

    func boundElements(of nodeType: NodeType) -> [BoundElement] {
        let nodes = nodes(ofType: nodeType).map { BoundElement.node($0) }
        let detailed = groups.filter { self.nodeType(of: $0) == nodeType }.map { BoundElement.detailedNode($0) }
        return nodes + detailed
    }

    /// What a candidate list counts against a maximum: the edges of `edgeType`
    /// that already count for the element `node` would count for, so an offer and
    /// the check never disagree (ADR-0011).
    func count(edgesOf edgeType: EdgeType, at node: Node, end: VEdgeEnd) -> Int {
        let element = boundElement(at: node, declared: edgeType.nodeType(at: end))
        return counted(edgesOf: edgeType).filter { $0.element(at: end) == element }.count
    }

    func count(edgesOf edgeType: EdgeType, from: Node, to: Node) -> Int {
        let source = boundElement(at: from, declared: edgeType.from)
        let target = boundElement(at: to, declared: edgeType.to)
        return counted(edgesOf: edgeType).filter { $0.from == source && $0.to == target }.count
    }

    /// The edges of `edgeType`, each with the elements its ends count for.
    func counted(edgesOf edgeType: EdgeType) -> [CountedEdge] {
        edges.compactMap { edge in
            guard let actual = try? self.edgeType(for: edge.id), actual.id == edgeType.id else { return nil }
            let ends = boundEnds(of: edge, typed: edgeType)
            return CountedEdge(edge: edge, from: ends.from, to: ends.to)
        }
    }
}

extension VGraph {
    /// Shared by `connectCandidates(from:to:)` and `successorCandidates(from:)`,
    /// so the two offers count a [[Bound]] the same way.
    func exhausted(
        _ definition: TypedAttributeDefinition<Int>, of nodeType: NodeType, at node: Node, end: VEdgeEnd
    ) -> Bool {
        exhausted(definition, of: nodeType, count: degree(of: node, end: end))
    }

    func exhausted(_ definition: TypedAttributeDefinition<Int>, of nodeType: NodeType, count: @autoclosure () -> Int) -> Bool {
        Self.isReached((try? get(nodeType: nodeType, attribute: definition)) ?? Bound.unbounded, by: count)
    }

    func exhausted(_ definition: TypedAttributeDefinition<Int>, of edgeType: EdgeType, count: @autoclosure () -> Int) -> Bool {
        Self.isReached((try? get(edgeType: edgeType.id, attribute: definition)) ?? Bound.unbounded, by: count)
    }

    /// Counting walks every edge, and most maxima are unstated.
    private static func isReached(_ max: Int, by count: () -> Int) -> Bool {
        Bound.isStated(max) && count() >= max
    }

    private func degree(of node: Node, end: VEdgeEnd) -> Int {
        edges.filter { $0.node(at: end) == node }.count
    }
}
