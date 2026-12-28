extension VGraph {
    /// One picture and one table: of the nodes of `types`, or of the whole diagram without any.
    func overviewReport(of types: [NodeType], figures: Bool) throws(VError) -> Report {
        let title: String = try get(attribute: Attributes.Group.label)
        let shown = types.isEmpty ? boxes : types.flatMap { boundElements(of: $0) }
        guard !shown.isEmpty else { return Report(title: "Overview: \(title)", blocks: [.noNodes(of: types)]) }

        let figure = figures ? [Report.Block.figure(try overviewFigure(of: types))] : []
        return Report(title: "Overview: \(title)", blocks: figure + [table(of: shown)])
    }

    func overviewFigure(of types: [NodeType]) throws(VError) -> Report.Figure {
        let names = types.map { $0.id }
        let rule = ViewRule.include(Selector(types.isEmpty ? .everything : .nodeTypes(names)))
        let caption = types.isEmpty ? "The whole diagram" : names.joined(separator: ", ")
        return Report.Figure(caption: caption, graph: try showing([rule]))
    }
}
