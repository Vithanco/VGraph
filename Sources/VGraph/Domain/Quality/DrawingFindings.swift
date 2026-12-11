/// What the layout made of the view it drew. Found only after drawing, and the
/// same for every notation.
public enum DrawingFindings {
    static let windingFrom = 3

    public static func all(in graph: VGraph) -> [MessageWithSeverity] {
        unroutedEdges(in: graph) + overlappingNodes(in: graph) + windingEdges(in: graph)
    }

    /// The renderer stands in a plain line for such an edge, which drops its
    /// direction and label, so the drawing says less than the document.
    public static func unroutedEdges(in graph: VGraph) -> [MessageWithSeverity] {
        guard (try? graph.get(attribute: Attributes.Group.splines)) != "none" else { return [] }
        return graph.edges.compactMap { edge in
            let route = try? graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData)
            guard route?.splinePoints.isEmpty ?? true else { return nil }
            return MessageWithSeverity(
                message:
                    "Edge from \"\(graph.name(of: edge.from))\" to \"\(graph.name(of: edge.to))\" could not be routed: it is drawn as a plain straight line, without arrowhead or label",
                severity: .error,
                target: .edge(from: edge.from.description, to: edge.to.description))
        }
    }

    /// More than a point each way, so that boxes that only touch are not reported.
    public static func overlappingNodes(in graph: VGraph) -> [MessageWithSeverity] {
        let boxes: [(node: Node, box: VRect)] = graph.nodes.compactMap { node in
            guard let centre = try? graph.get(node: node, attribute: Attributes.Node.layoutedPos),
                let size = try? graph.get(node: node, attribute: Attributes.Node.layoutedSize)
            else { return nil }
            return (
                node,
                VRect(x: centre.x - size.width / 2, y: centre.y - size.height / 2, width: size.width, height: size.height)
            )
        }
        var findings: [MessageWithSeverity] = []
        for (index, first) in boxes.enumerated() {
            for second in boxes[(index + 1)...] where overlap(first.box, second.box) {
                findings.append(
                    MessageWithSeverity(
                        message:
                            "Nodes \"\(graph.name(of: first.node))\" and \"\(graph.name(of: second.node))\" overlap in the drawing",
                        severity: .warning,
                        target: .node(first.node.description)))
            }
        }
        return findings
    }

    private static func overlap(_ a: VRect, _ b: VRect) -> Bool {
        let across = min(a.maxX, b.maxX) - max(a.minX, b.minX)
        let down = min(a.maxY, b.maxY) - max(a.minY, b.minY)
        return across > 1 && down > 1
    }

    public static func windingEdges(in graph: VGraph) -> [MessageWithSeverity] {
        let direction = (try? graph.get(attribute: Attributes.Group.layoutDirection)) ?? .topToBottom
        return graph.edges.compactMap { edge in
            guard let layout = try? graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData) else { return nil }
            let turns = layout.turnsBack(in: direction)
            guard turns >= windingFrom else { return nil }
            return MessageWithSeverity(
                message:
                    "Edge from \"\(graph.name(of: edge.from))\" to \"\(graph.name(of: edge.to))\" winds: its line turns back \(numberInWords(turns)) times",
                severity: .warning,
                target: .edge(from: edge.from.description, to: edge.to.description))
        }
    }
}
