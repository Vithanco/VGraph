import VGraph

extension TransformStep.Id {
    public static var fitEdgeEnds: Self { "fitEdgeEnds" }
}

extension DisplayPipeline {
    /// Carries each edge end from the box Graphviz gave its node on to what the
    /// node draws, so the renderer and the editor's end handles share one end.
    public static var fitEdgeEnds: TransformStep {
        TransformStep(.fitEdgeEnds, requires: [.layoutGraph]) { (graph: VGraph) throws(VError) in
            var result = graph
            for edge in graph.edges {
                guard let layout = try? graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData),
                    !layout.splinePoints.isEmpty
                else { continue }
                let fitted = layout.meeting(
                    tailOutline: outline(of: edge.from, in: graph), headOutline: outline(of: edge.to, in: graph))
                if fitted != layout {
                    result = try result.setting(edge: edge.id, attribute: Attributes.Edge.layoutData(fitted))
                }
            }
            return result
        }
    }
}

private func outline(of node: Node, in graph: VGraph) -> [VRect] {
    guard let centre = try? graph.get(node: node, attribute: Attributes.Node.layoutedPos),
        let size = try? graph.get(node: node, attribute: Attributes.Node.layoutedSize)
    else { return [] }
    let style = (try? graph.get(node: node, attribute: Attributes.Node.style)) ?? NodeStyleLayout.bareText
    let textSize = try? graph.get(node: node, attribute: Attributes.Node.nodeTextSize)
    return style.outline(
        in: VRect(x: centre.x - size.width / 2, y: centre.y - size.height / 2, width: size.width, height: size.height),
        textSize: textSize)
}
