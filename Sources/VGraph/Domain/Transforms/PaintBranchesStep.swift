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
            guard let centre = Centre(of: graph) else { return graph }
            return try graph.writing(
                centre.branches.enumerated().flatMap { index, branch in
                    branch.map { (key: ItemKey($0), attribute: Attributes.Node.branchNumber(index + 1)) }
                })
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
            let coloured = try graph.writing(
                graph.edges.flatMap { edge in
                    lineLook(of: edge, in: graph).map { (key: ItemKey(edge.id), attribute: $0) }
                }
                    + graph.nodes.filter {
                        startsABranch($0, in: graph, topology: topology)
                            && graph.explicitValue(Attributes.Node.fontWeight.asDefinition, for: ItemKey($0)) == nil
                    }.map { (key: ItemKey($0), attribute: Attributes.Node.fontWeight(.medium)) })
            // As text, because a stored colour comes back without its token's id.
            guard graph.effectiveNodeLayout(for: NodeTypes.node)?.asString == nodeLook.asString else { return coloured }
            let unfilled = graph.nodes(ofType: NodeTypes.node).filter {
                graph.ownAttributes(node: $0)[Attributes.Node.backgroundColor.id] == nil
            }
            return try coloured.writing(
                unfilled.map { node in
                    (
                        key: ItemKey(node),
                        attribute: Attributes.Node.style(look(of: node, in: coloured, topology: topology))
                    )
                })
        }
    }

    /// What the author, or a `vnotation`, says about a line stays.
    private static func lineLook(of edge: Edge, in graph: VGraph) -> [Attribute] {
        guard let number = graph.branchNumber(of: edge.to) else { return [] }
        let width =
            graph.branchNumber(of: edge.from) == nil ? BranchColors.innerLineWidth : BranchColors.outerLineWidth
        return [
            Attributes.Edge.color(BranchColors.branch(number).line.resolve(darkMode: false)),
            Attributes.Edge.penwidth(width),
        ].filter { graph.explicitValue($0.definition, for: ItemKey(edge.id)) == nil }
    }

    /// So does a node that is drawn without what it hangs on.
    private static func startsABranch(_ node: Node, in graph: VGraph, topology: GraphTopology) -> Bool {
        graph.branchNumber(of: node) != nil && lineFromItsBranch(to: node, in: graph, topology: topology) == nil
    }

    private static func lineFromItsBranch(to node: Node, in graph: VGraph, topology: GraphTopology) -> Edge? {
        topology.incomingEdges(of: node).first { graph.branchNumber(of: $0.from) != nil }
    }

    private static func look(of node: Node, in graph: VGraph, topology: GraphTopology) -> NodeStyleLayout {
        let colors = graph.branchNumber(of: node).map { BranchColors.branch($0) }
        let given = graph.ownAttributes(node: node)[Attributes.Node.fontColor.id].flatMap { try? VColor.fromString($0) }
        let text = given.map { .literal($0) } ?? colors?.text ?? nodeText
        if let colors, let incoming = lineFromItsBranch(to: node, in: graph, topology: topology), graph.laidOutToBothSides {
            let line = (try? graph.get(edge: incoming.id, attribute: Attributes.Edge.color)).map { .literal($0) } ?? colors.line
            return .underlinedText(color: text, line: line, width: BranchColors.outerLineWidth)
        }
        let hasMore = !(topology.outgoingTargets[node] ?? []).isEmpty
        guard hasMore || startsABranch(node, in: graph, topology: topology) else { return .textAlone(color: text) }
        return .filledBox(fill: colors?.fill ?? nodeFill, textColor: text)
    }
}
