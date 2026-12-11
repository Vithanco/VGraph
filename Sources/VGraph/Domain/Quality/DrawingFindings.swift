/// What the layout made of the view it drew. Found only after drawing, and the
/// same for every notation.
public enum DrawingFindings {
    static let windingFrom = 3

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
