import VGraph

/// Leads the lines of a [[Manual layout]] around the nodes in their way.
///
/// Graphviz works out every line against every node, which took six seconds for a
/// map of 500. A line only depends on the nodes it would run into, so each is asked
/// for with those alone, and again with any further node the answer runs into.
struct LinesAroundNodes {
    private let graph: VGraph
    private let reversed: Set<Edge.Id>
    private let boxes: [(node: Node, box: VRect)]
    private let exporter = DotExporter(forLayout: true)

    init(of graph: VGraph, reversed: Set<Edge.Id>) {
        self.graph = graph
        self.reversed = reversed
        boxes = graph.nodes.compactMap { node in
            graph.boxAtPosition(of: node).map { (node, $0.grown(by: Double(VGraph.roomForLines))) }
        }
    }

    func lines(
        insteadOf straight: [String: EdgeLayoutData], drawing: (String) throws(VError) -> GraphLayoutData
    ) throws(VError) -> [String: EdgeLayoutData] {
        var lines: [String: EdgeLayoutData] = [:]
        var texts: [Node: String] = [:]
        for edges in edgesByEnds where edges[0].from != edges[0].to {
            let known = edges.compactMap { straight[$0.id.description] }
            // Graphviz keeps several lines between the same two nodes apart, but not straight ones.
            guard edges.count > 1 || !nodes(inTheWayOf: known, between: edges[0]).isEmpty else { continue }
            lines.merge(try around(edges, from: known, texts: &texts, drawing: drawing)) { $1 }
        }
        return lines
    }

    private func around(
        _ edges: [Edge], from straight: [EdgeLayoutData], texts: inout [Node: String],
        drawing: (String) throws(VError) -> GraphLayoutData
    ) throws(VError) -> [String: EdgeLayoutData] {
        guard let start = graph.boxAtPosition(of: edges[0].from) else { return [:] }
        var met: Set<Node> = []
        var lines: [String: EdgeLayoutData] = [:]
        var further = nodes(inTheWayOf: straight, between: edges[0])
        repeat {
            met.formUnion(further)
            let shown = met.union([edges[0].from, edges[0].to])
            // Where nodes leave no room for a line, Graphviz draws it straight, and complains.
            guard !VRect.anyIntersect(boxes.filter { shown.contains($0.node) }.map { $0.box.grown(by: 1) }) else { return lines }
            var text = ""
            for (node, _) in boxes where shown.contains(node) {
                let written = if let known = texts[node] { known } else { try exporter.formatNode(node, in: graph) }
                texts[node] = written
                text += written
            }
            let drawn = try drawing(exporter.excerpt(nodes: text, edges: edges, of: graph, reversed: reversed))
            lines =
                drawn.turningRound(edges: Set(edges.filter { reversed.contains($0.id) }.map { $0.id.description }))
                .moved(toHave: edges[0].from, at: start.center).edgeLayouts
            further = nodes(inTheWayOf: Array(lines.values), between: edges[0]).subtracting(met)
        } while !further.isEmpty
        return lines
    }

    private func nodes(inTheWayOf lines: [EdgeLayoutData], between ends: Edge) -> Set<Node> {
        lines.map { $0.drawnLine() }.reduce(into: []) { found, line in
            guard let around = VRect(holding: line) else { return }
            for (node, box) in boxes {
                guard box.minX <= around.maxX, box.maxX >= around.minX, box.minY <= around.maxY, box.maxY >= around.minY,
                    node != ends.from, node != ends.to, !found.contains(node)
                else { continue }
                if zip(line, line.dropFirst()).contains(where: { box.isCrossed(from: $0, to: $1) }) { found.insert(node) }
            }
        }
    }

    private var edgesByEnds: [[Edge]] {
        let grouped = Dictionary(grouping: graph.edges) { Set([$0.from, $0.to]) }
        return graph.edges.map { Set([$0.from, $0.to]) }.uniqued().compactMap { grouped[$0] }
    }
}
