import VGraph

extension TransformStep.Id {
    public static var applyTextWrapping: Self { "applyTextWrapping" }
}

extension DisplayPipeline {
    /// One rule for nodes and edges: Graphviz lays an edge label out as a node of its own.
    public static var applyTextWrapping: TransformStep {
        TransformStep(.applyTextWrapping) { (graph: VGraph) throws(VError) in
            let maxWidth =
                (try? graph.get(attribute: Attributes.Group.maxNodeWidth)) ?? Attributes.Group.maxNodeWidth.defaultValue
            var result = graph
            for node in graph.nodes {
                let label = (try? graph.get(node: node, attribute: Attributes.Node.label)) ?? ""
                let lines = TextWrapping.findOptimalLineBreaks(
                    label, font: graph.font(of: node), weight: graph.fontWeight(of: node), maxWidth: maxWidth)
                result = try result.setting(node: node, attribute: Attributes.Node.wrappedText(lines))
            }
            for edge in graph.edges {
                let label = (try? graph.get(edge: edge.id, attribute: Attributes.Edge.label)) ?? ""
                guard !label.isEmpty else { continue }
                let lines = TextWrapping.findOptimalLineBreaks(label, font: graph.font(of: edge), maxWidth: maxWidth)
                result = try result.setting(edge: edge.id, attribute: Attributes.Edge.wrappedText(lines))
            }
            return result
        }
    }
}
