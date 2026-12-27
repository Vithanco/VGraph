// The two directions that put the root in the middle (ADR-0047).

extension VGraph {
    var laidOutToBothSides: Bool { (try? get(attribute: Attributes.Group.layoutDirection)) == .bothSides }

    /// The direction decides how lines are drawn until the author does.
    public var leavesLinesToDirection: Bool {
        (try? get(attribute: Attributes.Group.splines)) == Attributes.Group.splines.defaultValue
    }

    /// What runs leftwards from the centre of a two-sided layout.
    public var edgesRunningLeft: Set<Edge.Id> {
        guard laidOutToBothSides, let centre = Centre(of: self) else { return [] }
        return Set(edges.filter { centre.runsLeft($0) }.map { $0.id })
    }
}

/// The root everything hangs on, and its branches in the order of the document.
struct Centre {
    let node: Node
    let branches: [Set<Node>]
    private let left: Set<Node>

    /// `nil` where no node can be the root.
    init?(of graph: VGraph) {
        let topology = GraphTopology(edges: graph.edges)
        let typed = graph.typesNothingMayLeadInto.flatMap { graph.nodes(ofType: $0) }
        let candidates = typed.isEmpty ? graph.nodes.filter { (topology.incomingSources[$0] ?? []).isEmpty } : typed
        let roots = graph.inDeclarationOrder(candidates)
            .map { (node: $0, size: topology.reachable(from: [$0], past: { _ in true }).count) }
        guard let largest = roots.map({ $0.size }).max(), let root = roots.first(where: { $0.size == largest }) else { return nil }
        node = root.node

        var taken: Set<Node> = [node]
        var branches: [(nodes: Set<Node>, height: Int)] = []
        for child in graph.inDeclarationOrder(Array(topology.outgoingTargets[node] ?? [])) where !taken.contains(child) {
            let nodes = topology.reachable(from: [child], past: { !taken.contains($0) }).subtracting(taken).union([child])
            taken.formUnion(nodes)
            branches.append((nodes, max(1, nodes.filter { (topology.outgoingTargets[$0] ?? []).isEmpty }.count)))
        }
        self.branches = branches.map { $0.nodes }
        let onTheRight = Self.evenSplit(branches.map { $0.height })
        left = branches.dropFirst(onTheRight).reduce(into: []) { $0.formUnion($1.nodes) }
    }

    /// An edge back to the centre, or across from the right, already points the way it is drawn.
    func runsLeft(_ edge: Edge) -> Bool {
        left.contains(edge.to) && (edge.from == node || left.contains(edge.from))
    }

    /// How many go first so that both halves are as high as each other, without
    /// changing the order; the first half is the larger when they cannot be.
    private static func evenSplit(_ heights: [Int]) -> Int {
        let total = heights.reduce(0, +)
        var first = 0
        var best = (count: 0, difference: Int.max)
        for (index, height) in heights.enumerated() {
            first += height
            let difference = abs(total - 2 * first)
            if difference <= best.difference { best = (index + 1, difference) }
        }
        return best.count
    }
}
