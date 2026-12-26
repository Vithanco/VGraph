/// Precomputed structural indexes for a graph's edges.
/// Built in a single O(E) pass. Reuse across multiple analyses to avoid redundant computation.
public struct GraphTopology {
    public let outgoingTargets: [Node: Set<Node>]

    public let incomingSources: [Node: Set<Node>]

    /// In the order the edges were given, with a self-loop listed once. Callers
    /// write their results out in the order they walk this, so the order is part
    /// of the contract. `VGraph.edges` is grouped by source node, not by line.
    private let incident: [Node: [Edge]]

    public init(edges: some Sequence<Edge>) {
        var outgoing: [Node: Set<Node>] = [:]
        var incoming: [Node: Set<Node>] = [:]
        var incident: [Node: [Edge]] = [:]

        for edge in edges {
            outgoing[edge.from, default: []].insert(edge.to)
            incoming[edge.to, default: []].insert(edge.from)
            incident[edge.from, default: []].append(edge)
            if edge.to != edge.from {
                incident[edge.to, default: []].append(edge)
            }
        }

        self.outgoingTargets = outgoing
        self.incomingSources = incoming
        self.incident = incident
    }

    public func incidentEdges(of node: Node) -> [Edge] {
        incident[node] ?? []
    }

    public func incomingEdges(of node: Node) -> [Edge] {
        incidentEdges(of: node).filter { $0.to == node }
    }

    public func outgoingEdges(of node: Node) -> [Edge] {
        incidentEdges(of: node).filter { $0.from == node }
    }

    /// Every node a walk along the edges arrives at, going on only past those that
    /// `passes` allows; a start itself only if a loop leads back to it.
    func reachable(from starts: [Node], past passes: (Node) -> Bool) -> Set<Node> {
        var reached: Set<Node> = []
        var pending = starts.flatMap { outgoingTargets[$0] ?? [] }
        while let node = pending.popLast() {
            guard reached.insert(node).inserted, passes(node) else { continue }
            pending.append(contentsOf: outgoingTargets[node] ?? [])
        }
        return reached
    }

    /// Treats edges as undirected (A→B means A and B are in the same component).
    /// Only considers nodes in the provided collection; a node without edges
    /// forms its own singleton component.
    public func connectedComponents(nodes: some Collection<Node>) -> [Set<Node>] {
        var visited: Set<Node> = []
        var components: [Set<Node>] = []

        for node in nodes where !visited.contains(node) {
            var component: Set<Node> = []
            var queue: [Node] = [node]
            while !queue.isEmpty {
                let current = queue.removeLast()
                guard !visited.contains(current) else { continue }
                visited.insert(current)
                component.insert(current)
                let neighbors = (outgoingTargets[current] ?? []).union(incomingSources[current] ?? [])
                queue += neighbors.filter { !visited.contains($0) }
            }
            components.append(component)
        }
        return components
    }
}
