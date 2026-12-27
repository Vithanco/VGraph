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

    public static let startsBranch = TypedAttributeDefinition<Bool>(
        id: "node.startsBranch",
        name: "Starts Branch",
        description: "Whether this node hangs on the centre itself. Runtime-only.",
        defaultValue: false,
        target: .node
    )
}

extension VGraph {
    static var recordBranchesStep: TransformStep {
        TransformStep(.recordBranches, recordsStructure: true) { (graph: VGraph) throws(VError) in
            guard let centre = Centre(of: graph) else { return graph }
            let numbers = centre.branches.enumerated().flatMap { index, branch in
                branch.map { (key: ItemKey($0), attribute: Attributes.Node.branchNumber(index + 1)) }
            }
            let starts = Set(graph.edges.filter { $0.from == centre.node }.map { $0.to })
                .map { (key: ItemKey($0), attribute: Attributes.Node.startsBranch(true)) }
            return try graph.writing(numbers + starts)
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
            let mainBranches = graph.nodes.filter { startsABranch($0, in: graph, topology: topology) }
            let lines = graph.edges.flatMap { edge in
                lineLook(of: edge, in: graph).map { (key: ItemKey(edge.id), attribute: $0) }
            }
            let weights = mainBranches.map { (key: ItemKey($0), attribute: Attributes.Node.fontWeight(.medium)) }
            // What the author, or a `vnotation`, says stays.
            let coloured = try graph.writing(
                (lines + weights).filter { graph.explicitValue($0.attribute.definition, for: $0.key) == nil })
            // As text, because a stored colour comes back without its token's id.
            guard graph.effectiveNodeLayout(for: NodeTypes.node)?.asString == nodeLook.asString else { return coloured }
            let unfilled = graph.nodes(ofType: NodeTypes.node).filter {
                graph.ownAttributes(node: $0)[Attributes.Node.backgroundColor.id] == nil
            }
            let starts = Set(mainBranches)
            return try coloured.writing(
                unfilled.map { node in
                    let look = look(of: node, startsABranch: starts.contains(node), in: coloured, topology: topology)
                    return (key: ItemKey(node), attribute: Attributes.Node.style(look))
                })
        }
    }

    private static func lineLook(of edge: Edge, in graph: VGraph) -> [Attribute] {
        guard let number = graph.branchNumber(of: edge.to) else { return [] }
        let width =
            graph.branchNumber(of: edge.from) == nil ? BranchColors.innerLineWidth : BranchColors.outerLineWidth
        return [
            Attributes.Edge.color(BranchColors.branch(number).line.resolve(darkMode: false)),
            Attributes.Edge.penwidth(width),
        ]
    }

    /// A node that is drawn without what it hangs on starts one too.
    private static func startsABranch(_ node: Node, in graph: VGraph, topology: GraphTopology) -> Bool {
        guard graph.branchNumber(of: node) != nil else { return false }
        return (try? graph.get(node: node, attribute: Attributes.Node.startsBranch)) == true
            || lineFromItsBranch(to: node, in: graph, topology: topology) == nil
    }

    private static func lineFromItsBranch(to node: Node, in graph: VGraph, topology: GraphTopology) -> Edge? {
        topology.incomingEdges(of: node).first { graph.branchNumber(of: $0.from) != nil }
    }

    private static func look(
        of node: Node, startsABranch: Bool, in graph: VGraph, topology: GraphTopology
    ) -> NodeStyleLayout {
        let colors = graph.branchNumber(of: node).map { BranchColors.branch($0) }
        let given = graph.ownAttributes(node: node)[Attributes.Node.fontColor.id].flatMap { try? VColor.fromString($0) }
        let text = given.map { .literal($0) } ?? colors?.text ?? nodeText
        if let colors, !startsABranch, graph.laidOutToBothSides,
            let incoming = lineFromItsBranch(to: node, in: graph, topology: topology)
        {
            let line = (try? graph.get(edge: incoming.id, attribute: Attributes.Edge.color)).map { .literal($0) } ?? colors.line
            return .underlinedText(color: text, line: line, width: BranchColors.outerLineWidth)
        }
        let hasMore = !(topology.outgoingTargets[node] ?? []).isEmpty
        guard hasMore || startsABranch else { return .textAlone(color: text) }
        return .filledBox(fill: colors?.fill ?? nodeFill, textColor: text)
    }
}
