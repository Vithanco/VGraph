// The two directions that put the root in the middle. Graphviz has no such
// direction, so what it is asked instead is decided here, once for the DOT that is
// written and the layout that is read back (ADR-0047).

extension VGraph {
    private var direction: LayoutDirection {
        (try? get(attribute: Attributes.Group.layoutDirection)) ?? .topToBottom
    }

    /// The Graphviz engine that draws this diagram.
    public var layoutEngineName: String {
        let named: String = (try? get(graphAttribute: Attributes.Group.layoutEngine)) ?? "dot"
        return named == "dot" && direction == .radial ? "neato" : named
    }

    /// Whether radial decides how lines are drawn: it does until the author does.
    public var curvesItsLines: Bool {
        direction == .radial
            && (try? get(attribute: Attributes.Group.splines)) == Attributes.Group.splines.defaultValue
    }

    /// The edges the layout engine is given head to tail, so that it ranks them the
    /// other way: a [[Back link]] (ADR-0042), and what runs leftwards from the centre.
    public var edgesGivenReversed: Set<Edge.Id> {
        let left = direction == .bothSides ? CentreSplit(of: self) : nil
        return Set(edges.filter { isBackLink($0.id) != (left?.runsLeft($0) ?? false) }.map { $0.id })
    }
}

/// The root everything hangs on, and the branches drawn to the left of it.
struct CentreSplit {
    private let centre: Node
    private let left: Set<Node>

    /// `nil` where every node has something leading into it, so that none is the root.
    init?(of graph: VGraph) {
        let topology = GraphTopology(edges: graph.edges)
        func reached(from start: Node, avoiding taken: Set<Node>) -> Set<Node> {
            var found: Set<Node> = [start]
            var open = [start]
            while let node = open.popLast() {
                for next in topology.outgoingTargets[node] ?? [] where !taken.contains(next) && !found.contains(next) {
                    found.insert(next)
                    open.append(next)
                }
            }
            return found
        }

        let roots = graph.inDeclarationOrder(graph.nodes.filter { (topology.incomingSources[$0] ?? []).isEmpty })
            .map { (node: $0, size: reached(from: $0, avoiding: []).count) }
        guard let largest = roots.map({ $0.size }).max(), let root = roots.first(where: { $0.size == largest }) else { return nil }
        centre = root.node

        var taken: Set<Node> = [centre]
        var branches: [(nodes: Set<Node>, height: Int)] = []
        for child in graph.inDeclarationOrder(Array(topology.outgoingTargets[centre] ?? [])) where !taken.contains(child) {
            let nodes = reached(from: child, avoiding: taken)
            taken.formUnion(nodes)
            branches.append((nodes, max(1, nodes.filter { (topology.outgoingTargets[$0] ?? []).isEmpty }.count)))
        }
        let onTheRight = Self.evenSplit(branches.map { $0.height })
        left = branches.dropFirst(onTheRight).reduce(into: []) { $0.formUnion($1.nodes) }
    }

    /// An edge back to the centre, or across from the right, already points the way it is drawn.
    func runsLeft(_ edge: Edge) -> Bool {
        left.contains(edge.to) && (edge.from == centre || left.contains(edge.from))
    }

    /// How many go first so that both halves are as high as each other, without
    /// changing the order; the first half is the larger when they cannot be.
    static func evenSplit(_ heights: [Int]) -> Int {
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
