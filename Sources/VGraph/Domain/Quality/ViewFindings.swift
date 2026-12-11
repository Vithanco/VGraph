/// About the one view rendered, as against the model it shows.
public enum ViewFindings {
    /// A name with nothing behind it changes nothing the view shows, so without
    /// this a misspelt id would go unnoticed (ADR-0029).
    public static func unknownNames(in graph: VGraph, view name: String) -> [MessageWithSeverity] {
        guard let view = graph.views.first(where: { $0.name == name }) else { return [] }
        let nodes = Set(graph.nodes.map { $0.id })
        let groups = Set(graph.groups.map { $0.id.id })
        var reported: Set<String> = []
        var findings: [MessageWithSeverity] = []
        for rule in view.rules {
            let unknown: [(name: String, kind: String)]
            switch rule {
            case .include(let selector), .exclude(let selector):
                switch selector.subject {
                case .nodes(let names): unknown = names.filter { !nodes.contains($0) }.map { ($0, "node") }
                case .groups(let names): unknown = names.filter { !groups.contains($0) }.map { ($0, "group") }
                case .nodeTypes, .groupTypes, .everything: unknown = []
                }
            case .expand:
                unknown = []
            }
            for (missing, kind) in unknown where reported.insert(kind + " " + missing).inserted {
                findings.append(
                    MessageWithSeverity(
                        message: "View \"\(name)\" names \"\(missing)\", but there is no such \(kind)",
                        severity: .warning))
            }
        }
        return findings
    }
}
