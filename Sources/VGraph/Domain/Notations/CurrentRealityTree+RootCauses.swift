/// What a tree's effects come down to: its root causes, and the loops that keep
/// themselves going without any (ADR-0046). See [[Core problem]].
struct RootCauses {
    /// Loops that share a node are one.
    struct Loop {
        let nodes: [Node]
        /// The causes that lead into a loop that goes on without them, or that would each stop one that does not.
        let causes: [Node]
    }

    let undesirableEffects: Int
    let causes: [(cause: Node, effects: Int)]
    let selfSustaining: [(loop: Loop, effects: Int)]
    let dependent: [Loop]

    var most: Int { max(causes.map { $0.effects }.max() ?? 0, selfSustaining.map { $0.effects }.max() ?? 0) }

    init(_ graph: VGraph) {
        let tree = CausalTree(graph)
        let undesirable = Set(graph.nodes(ofType: Notations.CurrentRealityTree.NodeTypes.undesirableEffect))
        let lasting = tree.lasting(without: tree.rootCauses)
        let units = tree.loops(among: lasting)
        let onUnit = Set(units.flatMap { $0 })
        let reach = tree.rootCauses.map { (cause: $0, nodes: tree.reach(from: [$0], upTo: onUnit)) }

        undesirableEffects = undesirable.count
        causes = reach.map { ($0.cause, undesirable.intersection($0.nodes.subtracting(onUnit)).count) }
        selfSustaining = units.map { unit in
            let others = onUnit.subtracting(unit)
            let reached = tree.reach(from: unit, upTo: others).subtracting(others)
            let feeding = reach.filter { !$0.nodes.isDisjoint(with: unit) }.map { $0.cause }
            return (Loop(nodes: unit, causes: feeding), undesirable.intersection(reached).count)
        }
        dependent = tree.dependentLoops(lasting: lasting)
    }
}

/// Every node taken as true, and what still is when some are taken away.
struct CausalTree {
    private let topology: GraphTopology
    private let nodes: [Node]
    private let position: [Node: Int]
    private let ands: Set<Node>
    private let junctors: Set<Node>
    let rootCauses: [Node]

    init(_ graph: VGraph) {
        let topology = GraphTopology(edges: graph.edges)
        let nodes = graph.nodes
        let junctors = Set(nodes.filter { graph.isJunctor($0) })
        let givens = Set(graph.nodes(ofType: Notations.CurrentRealityTree.NodeTypes.given))
        self.topology = topology
        self.nodes = nodes
        self.position = Dictionary(zip(nodes, nodes.indices), uniquingKeysWith: { first, _ in first })
        self.junctors = junctors
        self.ands = junctors.filter { (try? graph.nodeType(for: $0))?.isAnd == true }
        self.rootCauses = nodes.filter {
            topology.incomingSources[$0] == nil && !givens.contains($0) && !junctors.contains($0)
        }
    }

    /// An AND falls with the first of its causes, any other node with the last.
    func lasting(without gone: [Node]) -> Set<Node> {
        var lasting = Set(nodes).subtracting(gone)
        var pending = gone
        while let node = pending.popLast() {
            for effect in topology.outgoingTargets[node] ?? [] where lasting.contains(effect) {
                let causes = topology.incomingSources[effect] ?? []
                let stands = ands.contains(effect) ? causes.isSubset(of: lasting) : !causes.isDisjoint(with: lasting)
                guard !stands else { continue }
                lasting.remove(effect)
                pending.append(effect)
            }
        }
        return lasting
    }

    /// `start` and all it leads to; a node of `border` is reached, but not passed.
    func reach(from start: [Node], upTo border: Set<Node>) -> Set<Node> {
        var reached = Set(start)
        var pending = start
        while let node = pending.popLast() {
            guard !border.contains(node) else { continue }
            for effect in topology.outgoingTargets[node] ?? [] where reached.insert(effect).inserted { pending.append(effect) }
        }
        return reached
    }

    /// The nodes on any loop that stays within `allowed`, one list for loops that share a node.
    /// Junctors alone claim nothing, so a loop of them is none.
    func loops(among allowed: Set<Node>) -> [[Node]] {
        let effects = nodes.map { node in allowed.contains(node) ? targets(of: node, in: allowed).compactMap { position[$0] } : [] }
        let component = stronglyConnectedComponents(effects)
        return Dictionary(grouping: nodes.indices, by: { component[$0] }).values
            .filter { $0.count > 1 || effects[$0[0]].contains($0[0]) }
            .filter { !$0.allSatisfy { junctors.contains(nodes[$0]) } }
            .sorted { $0[0] < $1[0] }
            .map { inLoopOrder(Set($0.map { nodes[$0] }), from: nodes[$0[0]]) }
    }

    /// The shortest loop through each node that falls, unless one already listed holds it.
    func dependentLoops(lasting: Set<Node>) -> [RootCauses.Loop] {
        let falling = loops(among: Set(nodes)).map { loop in loop.filter { !lasting.contains($0) } }
        guard falling.contains(where: { !$0.isEmpty }) else { return [] }
        let without = rootCauses.map { (cause: $0, lasting: self.lasting(without: [$0])) }
        let shortest = falling.flatMap { falling in
            falling.reduce(into: [[Node]]()) { found, node in
                if !found.contains(where: { $0.contains(node) }) { found.append(shortestLoop(through: node)) }
            }
        }
        return shortest.map { $0.filter { !junctors.contains($0) } }.uniqued().filter { !$0.isEmpty && !runs($0, within: lasting) }.map { loop in
            RootCauses.Loop(nodes: loop, causes: without.filter { !runs(loop, within: $0.lasting) }.map { $0.cause })
        }
    }

    /// Several junctors between the same two nodes are ways round one loop.
    private func runs(_ loop: [Node], within lasting: Set<Node>) -> Bool {
        let passable = junctors.intersection(lasting)
        return lasting.isSuperset(of: loop)
            && zip(loop, loop[1...] + loop[..<1]).allSatisfy { cause, effect in
                var pending = [cause]
                var seen: Set<Node> = []
                while let node = pending.popLast() {
                    let next = topology.outgoingTargets[node] ?? []
                    if next.contains(effect) { return true }
                    pending.append(contentsOf: next.intersection(passable).filter { seen.insert($0).inserted })
                }
                return false
            }
    }

    /// `node` must be on a loop.
    private func shortestLoop(through node: Node) -> [Node] {
        let everywhere = Set(nodes)
        var cameFrom: [Node: Node] = [:]
        var pending = [node]
        var next = 0
        while next < pending.count, cameFrom[node] == nil {
            let current = pending[next]
            next += 1
            for effect in targets(of: current, in: everywhere) where cameFrom[effect] == nil {
                cameFrom[effect] = current
                pending.append(effect)
            }
        }
        var loop = [node]
        while let cause = cameFrom[loop[loop.count - 1]], cause != node { loop.append(cause) }
        loop.reverse()
        let first = loop.indices.min { (position[loop[$0]] ?? 0) < (position[loop[$1]] ?? 0) } ?? 0
        return Array(loop[first...] + loop[..<first])
    }

    private func targets(of node: Node, in allowed: Set<Node>) -> [Node] {
        (topology.outgoingTargets[node] ?? []).filter { allowed.contains($0) }
            .sorted { (position[$0] ?? 0) < (position[$1] ?? 0) }
    }

    private func inLoopOrder(_ loop: Set<Node>, from start: Node) -> [Node] {
        var ordered: [Node] = []
        var pending = [start]
        while let node = pending.popLast() {
            guard !ordered.contains(node) else { continue }
            ordered.append(node)
            pending.append(contentsOf: targets(of: node, in: loop).reversed())
        }
        return ordered
    }
}
