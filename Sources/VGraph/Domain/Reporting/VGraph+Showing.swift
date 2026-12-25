extension VGraph {
    // The space keeps it from being the name of a view the author declared.
    private static let figureView = "report figure"

    private func choosing(_ rules: [ViewRule]) throws(VError) -> VGraph {
        try declaring(view: ViewDeclaration(name: Self.figureView, rules: rules))
    }

    /// The graph to draw for a figure that shows only what `rules` choose.
    func showing(_ rules: [ViewRule]) throws(VError) -> VGraph {
        try choosing(rules).displaying(view: Self.figureView)
    }

    func figure(of element: BoundElement, reach: Selector.Reach) throws(VError) -> Report.Figure {
        Report.Figure(caption: name(of: element), graph: try showing([element.included(reach: reach)]))
    }

    /// What `figure(of:reach:)` shows, without the junctors: they say nothing by themselves.
    func boxes(around element: BoundElement, reach: Selector.Reach) throws(VError) -> [BoundElement] {
        let chosen = try choosing([element.included(reach: reach)]).subset(of: Self.figureView)
        return boxes.filter { box in
            switch box {
            case .node(let node): return chosen.nodes.contains(node.id)
            case .detailedNode(let group): return chosen.groups.contains(group.id.id)
            }
        }
    }

    var boxes: [BoundElement] {
        inDeclarationOrder(nodes).filter { !isJunctor($0) }.map { .node($0) }
            + inDeclarationOrder(groups).filter { nodeType(of: $0) != nil }.map { .detailedNode($0) }
    }

    /// Leaves out a column nothing would stand in.
    func table(of elements: [BoundElement]) -> Report.Block {
        let hasNotes = elements.contains { !note(on: $0).isEmpty }
        return .table(
            of: elements,
            [
                Report.Column("Name") { element in
                    let name = name(of: element)
                    return [url(of: element.target).map { .link(name, url: $0) } ?? .plain(name)]
                },
                Report.Column("Type") { [.plain(nodeType(of: $0))] },
            ] + (hasNotes ? [Report.Column("Note") { [.plain(note(on: $0))] }] : []))
    }

    private func nodeType(of element: BoundElement) -> String {
        switch element {
        case .node(let node): return (try? nodeType(for: node))?.id ?? ""
        case .detailedNode(let group): return nodeType(of: group)?.id ?? ""
        }
    }

    private func note(on element: BoundElement) -> String {
        let tooltip = Attributes.Node.tooltip
        switch element {
        case .node(let node): return (try? get(node: node, attribute: tooltip)) ?? ""
        case .detailedNode(let group): return (try? get(group: group, attribute: tooltip)) ?? ""
        }
    }
}

extension BoundElement {
    fileprivate var target: VCommandTarget {
        switch self {
        case .node(let node): return .node(node)
        case .detailedNode(let group): return .group(group)
        }
    }

    /// A detailed node is a group to a view.
    fileprivate func included(reach: Selector.Reach) -> ViewRule {
        switch self {
        case .node(let node): return .include(Selector(.nodes([node.id]), reach: reach))
        case .detailedNode(let group): return .include(Selector(.groups([group.id.id]), reach: reach))
        }
    }
}

extension Report.Block {
    static func noNodes(of types: [NodeType]) -> Report.Block {
        let which = types.isEmpty ? "" : " of type \(types.map { $0.id }.joined(separator: ", "))"
        return .paragraph([.plain("The diagram has no nodes\(which).")])
    }
}
