import VGraph

extension VGraphApplication {
    /// Where the full model shows each node. The nodes of a folded group are not
    /// shown: they keep the arrangement they have unfolded, starting at its box.
    func shownPositions(of graph: VGraph) throws(VError) -> [Node: VPoint] {
        let shown = try displayPipeline(try graph.displaying(view: nil)).drawnCorners()
        let boxes = graph.groups.filter { shown[Node($0)] != nil }
        let nodes = Set(graph.nodes)
        let visible = shown.filter { nodes.contains($0.key) }
        guard !boxes.isEmpty else { return visible }

        let unfolded = try displayPipeline(try graph.unfoldingAll().displaying(view: nil)).drawnCorners()
        var positions = visible
        for group in boxes {
            let hidden = try graph.allContent(of: group).nodes.compactMap { node in unfolded[node].map { (node, $0) } }
            guard let box = shown[Node(group)], let start = VRect(holding: hidden.map { $0.1 })?.origin else { continue }
            for (node, corner) in hidden { positions[node] = corner - start + box }
        }
        return positions
    }

    /// Every node with a position, where it is drawn. A driver without a layout
    /// engine cannot tell for a diagram that has none at all, and leaves it as it is.
    func positioningAll(_ graph: VGraph) -> VGraph {
        guard graph.isLaidOutByHand, graph.nodes.contains(where: { graph.position(of: $0) == nil }),
            let positioned = try? positioning(try graph.unfoldingAll().displaying(view: nil))
        else { return graph }
        return (try? graph.takingPositions(from: positioned)) ?? graph
    }
}
