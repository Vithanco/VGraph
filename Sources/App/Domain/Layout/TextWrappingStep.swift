import VGraph

extension TransformStep.Id {
    public static var applyTextWrapping: Self { "applyTextWrapping" }
}

extension DisplayPipeline {
    /// Wraps node and edge labels to the max node width; produces `wrappedText`.
    /// One rule for both: Graphviz lays an edge label out as a node of its own.
    public static var applyTextWrapping: TransformStep {
        TransformStep(.applyTextWrapping) { (graph: VGraph) throws(VError) in
            let maxWidth: Double = (try? graph.get(attribute: Attributes.Group.maxNodeWidth)) ?? 300.0
            var result = graph
            for node in graph.nodes {
                let label = (try? graph.get(node: node, attribute: Attributes.Node.label)) ?? ""
                let lines = wrappedLines(label, font: graph.font(of: node), maxWidth: maxWidth)
                result = try result.setting(node: node, attribute: Attributes.Node.wrappedText(lines))
            }
            for edge in graph.edges {
                let label = (try? graph.get(edge: edge.id, attribute: Attributes.Edge.label)) ?? ""
                guard !label.isEmpty else { continue }
                let lines = wrappedLines(label, font: graph.font(of: edge), maxWidth: maxWidth)
                result = try result.setting(edge: edge.id, attribute: Attributes.Edge.wrappedText(lines))
            }
            return result
        }
    }
}

private func wrappedLines(_ label: String, font: VFont, maxWidth: Double) -> [String] {
    TextWrapping.findOptimalLineBreaks(
        label,
        characterWidthToHeightRatio: font.size * font.charWidthRatio,
        lineHeightMultiplier: font.size * 1.2,
        maxWidth: maxWidth
    ).lines
}
