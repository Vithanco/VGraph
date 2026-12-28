extension VGraph {
    func standardReport(of types: [NodeType], reach: Selector.Reach, figures: Bool) throws(VError) -> Report {
        let title: String = try get(attribute: Attributes.Group.label)
        let drawn = figures ? try recordingStructure() : nil
        let overview = try drawn.map { (drawn) throws(VError) in [Report.Block.figure(try drawn.overviewFigure(of: []))] } ?? []
        return Report(title: title, blocks: overview + (try sectionsOfDetails(of: types, reach: reach, drawn: drawn, listed: true)))
    }
}
