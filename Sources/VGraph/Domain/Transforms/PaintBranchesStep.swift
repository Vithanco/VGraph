// How a Mind Map's branches look. Which branch a node is in is found on the model
// and recorded, as back links are, so that hiding a branch in a view does not
// recolour the ones after it (ADR-0048). The look itself is asked of what is drawn.

extension TransformStep.Id {
    public static var paintBranches: Self { "paintBranches" }
    static var recordBranches: Self { "recordBranches" }
}

extension Attributes.Node {
    public static let branchNumber = TypedAttributeDefinition<Int>(
        id: "node.branchNumber",
        name: "Branch Number",
        description: "Which branch around the centre this node is in, 0 for none. Runtime-only.",
        defaultValue: 0,
        target: .node
    )
}

extension VGraph {
    static var recordBranchesStep: TransformStep {
        TransformStep(.recordBranches, recordsStructure: true) { (graph: VGraph) throws(VError) in
            guard !graph.completedSteps.contains(.recordBranches), let centre = Centre(of: graph) else { return graph }
            let numbered = centre.branches.enumerated().flatMap { branch in
                branch.element.map { (node: $0, number: branch.offset + 1) }
            }
            return try numbered.folding(graph) { (result, entry) throws(VError) in
                try result.setting(node: entry.node, attribute: Attributes.Node.branchNumber(entry.number))
            }
        }
    }

    func branchNumber(of node: Node) -> Int? {
        let number = (try? get(node: node, attribute: Attributes.Node.branchNumber)) ?? 0
        return number > 0 ? number : nil
    }
}

extension Notations.MindMap {
    static var paintBranchesStep: TransformStep {
        TransformStep(.paintBranches) { (graph: VGraph) throws(VError) in
            guard graph.completedSteps.contains(.recordBranches) else { return graph }
            let topology = GraphTopology(edges: graph.edges)
            let coloured = try graph.edges.folding(graph) { (result, edge) throws(VError) in
                try lineLook(of: edge, in: graph).folding(result) { (result, attribute) throws(VError) in
                    try result.setting(edge: edge.id, attribute: attribute)
                }
            }
            // As text, because a stored colour comes back without its token's id.
            guard graph.effectiveNodeLayout(for: NodeTypes.node)?.asString == nodeLook.asString else { return coloured }
            return try graph.nodes(ofType: NodeTypes.node).folding(coloured) { (result, node) throws(VError) in
                guard graph.ownAttributes(node: node)[Attributes.Node.backgroundColor.id] == nil else { return result }
                return try result.setting(
                    node: node, attribute: Attributes.Node.style(look(of: node, in: coloured, topology: topology)))
            }
        }
    }

    /// What the author, or a `vnotation`, says about a line stays.
    private static func lineLook(of edge: Edge, in graph: VGraph) throws(VError) -> [Attribute] {
        guard let number = graph.branchNumber(of: edge.to) else { return [] }
        let given = try graph.attributes(edge: edge.id)
        let width =
            graph.branchNumber(of: edge.from) == nil ? BranchColors.innerLineWidth : BranchColors.outerLineWidth
        return [
            Attributes.Edge.color(BranchColors.branch(number).line.resolve(darkMode: false)),
            Attributes.Edge.penwidth(width),
        ].filter { given[$0.id] == nil }
    }

    private static func look(of node: Node, in graph: VGraph, topology: GraphTopology) -> NodeStyleLayout {
        let colors = graph.branchNumber(of: node).map { BranchColors.branch($0) }
        let given = graph.ownAttributes(node: node)[Attributes.Node.fontColor.id].flatMap { try? VColor.fromString($0) }
        let text = given.map { .literal($0) } ?? colors?.text ?? nodeText
        // A node that is drawn without what it hangs on starts its branch.
        let incoming = topology.incomingEdges(of: node).first { graph.branchNumber(of: $0.from) != nil }
        let startsABranch = colors != nil && incoming == nil

        if let colors, let incoming, graph.laidOutToBothSides {
            let line = (try? graph.get(edge: incoming.id, attribute: Attributes.Edge.color)).map { .literal($0) } ?? colors.line
            return .underlinedText(color: text, line: line, width: BranchColors.outerLineWidth)
        }
        let hasMore = !(topology.outgoingTargets[node] ?? []).isEmpty
        guard startsABranch || hasMore else { return .textAlone(color: text) }
        return .filledBox(fill: colors?.fill ?? nodeFill, textColor: text)
    }
}
