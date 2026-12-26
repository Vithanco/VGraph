extension VGraph {
    /// Each node of `types` with everything within `reach` of it, drawn and listed.
    func detailsReport(of types: [NodeType], reach: Selector.Reach, figures: Bool) throws(VError) -> Report {
        let title: String = try get(attribute: Attributes.Group.label)
        // Every figure needs the loops of the whole diagram, so they are found once.
        let drawn = figures ? try recordingStructure() : nil
        let sections = try types.filter { !boundElements(of: $0).isEmpty }.map { (type) throws(VError) in
            Report.Block.section(
                type.id,
                try boundElements(of: type).map { (element) throws(VError) in
                    try details(of: element, reach: reach, drawn: drawn)
                })
        }
        return Report(title: "Details: \(title)", blocks: sections.isEmpty ? [.noNodes(of: types)] : sections)
    }

    private func details(of element: BoundElement, reach: Selector.Reach, drawn: VGraph?) throws(VError) -> Report.Block {
        let list = table(of: try boxes(around: element, reach: reach))
        guard let drawn else { return .section(name(of: element), [list]) }
        return .section(name(of: element), [.figure(try drawn.figure(of: element, reach: reach)), list])
    }
}
