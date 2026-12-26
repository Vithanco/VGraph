extension VGraph {
    /// What the checks say about the model, each problem beside the nodes around it.
    func findingsReport(figures: Bool) throws(VError) -> Report {
        let found = Notations.analyzeQuality(graph: self)
        let title: String = try get(attribute: Attributes.Group.label)
        // Every figure needs the loops of the whole diagram, so they are found once.
        let drawn = figures ? try recordingStructure() : nil
        let summary = "Errors: \(found.errors.count). Warnings: \(found.warnings.count)."
        let metrics = found.infos.map { Report.Entry([.plain($0.message)]) }
        let sections = [
            try section("Errors", found.errors, drawn: drawn),
            try section("Warnings", found.warnings, drawn: drawn),
            metrics.isEmpty ? nil : .section("Metrics", [.list(metrics)]),
        ]
        return Report(title: "Findings: \(title)", blocks: [.paragraph([.plain(summary)])] + sections.compactMap { $0 })
    }

    private func section(_ title: String, _ problems: [MessageWithSeverity], drawn: VGraph?) throws(VError) -> Report.Block? {
        guard !problems.isEmpty else { return nil }
        let blocks = try problems.map { (problem) throws(VError) -> Report.Block in
            .section(problem.message, try drawn?.figure(of: problem.target).map { [.figure($0)] } ?? [])
        }
        return .section(title, blocks)
    }

    func figure(of target: QualityTarget) throws(VError) -> Report.Figure? {
        switch target {
        case .graph:
            return nil
        case .node(let id):
            // A detailed node is a group to a view, and a node to a check.
            if case .group(let group)? = resolveCommandTarget(id: id) {
                return try figure(of: .detailedNode(group), reach: .around(.steps(1)))
            }
            return try figure(of: .node(Node(rawValue: id)), reach: .around(.steps(1)))
        case .edge(let from, let to):
            let ends = Selector(.nodes([from, to]), reach: .around(.steps(1)))
            return Report.Figure(
                caption: "\(name(of: Node(rawValue: from))) → \(name(of: Node(rawValue: to)))", graph: try showing([.include(ends)]))
        }
    }
}
