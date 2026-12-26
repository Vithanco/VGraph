extension TransformStep.Id {
    public static var unboxLeaves: Self { "unboxLeaves" }
}

extension Notations.MindMap {
    /// A Node nothing hangs on is its text alone. Asked of what is drawn, so a view
    /// that hides what hangs on a Node shows it as the end of its branch. A look
    /// the author gave the Node, or a `vnotation` its type, stays.
    static var unboxLeavesStep: TransformStep {
        TransformStep(.unboxLeaves) { (graph: VGraph) throws(VError) in
            let topology = GraphTopology(edges: graph.edges)
            let leaves = graph.nodes(ofType: NodeTypes.node).filter { (topology.outgoingTargets[$0] ?? []).isEmpty }
            return try leaves.folding(graph) { (result, leaf) throws(VError) in
                let own = graph.ownAttributes(node: leaf)
                // As text, because a stored colour comes back without its token's id.
                guard own[Attributes.Node.backgroundColor.id] == nil,
                    graph.effectiveNodeLayout(for: NodeTypes.node)?.asString == boxed.asString
                else { return result }
                let color = own[Attributes.Node.fontColor.id].flatMap { try? VColor.fromString($0) }
                let text = NodeStyleLayout.textAlone(color: color.map { .literal($0) } ?? nodeText)
                return try result.setting(node: leaf, attribute: Attributes.Node.style(text))
            }
        }
    }
}
