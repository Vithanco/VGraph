// The lines of a two-sided layout, drawn anew once Graphviz has placed the nodes:
// its own curves bend one line and not the next, and none ends on an underline
// (ADR-0048).

extension VGraph {
    /// Only lines without arrowheads and labels, whose places depend on the path
    /// Graphviz found, and only into a node that hangs on nothing else, as nothing
    /// lies between those two.
    public func curvingBranches() throws(VError) -> VGraph {
        guard laidOutToBothSides, leavesLinesToDirection, let centre = Centre(of: self)?.node else { return self }
        let topology = GraphTopology(edges: edges)
        let curved = edges.compactMap { edge -> (edge: Edge, layout: EdgeLayoutData)? in
            guard !isBackLink(edge.id), topology.incomingEdges(of: edge.to).count == 1,
                let layout = try? get(edge: edge.id, attribute: Attributes.Edge.layoutData), layout.isBareLine
            else { return nil }
            return (edge, layout)
        }
        guard !curved.isEmpty else { return self }

        // A group's frame, and a line that stays as it is, were drawn around where the node is.
        let curvedIds = Set(curved.map { $0.edge.id })
        let movable = nodes.filter { node in
            node != centre && (group(of: node) ?? .root) == .root
                && topology.incidentEdges(of: node).allSatisfy { curvedIds.contains($0.id) }
        }
        let columns = LayoutColumns(of: self)
        let linedUp = columns.linedUp(Set(movable), towards: centre)

        let placed = try movable.folding(self) { (result, node) throws(VError) in
            guard let box = linedUp.boxes[node], box != columns.boxes[node] else { return result }
            return try result.setting(
                node: node, attribute: Attributes.Node.layoutedPos(VPoint(x: box.midX, y: box.midY)))
        }
        return try curved.folding(placed) { (result, line) throws(VError) in
            guard let path = linedUp.path(from: line.edge.from, to: line.edge.to) else { return result }
            return try result.setting(
                edge: line.edge.id, attribute: Attributes.Edge.layoutData(line.layout.following(path)))
        }
    }

    /// Where layout put `node`; `nil` before it has.
    public func layoutedBox(of node: Node) -> VRect? {
        guard let centre = try? get(node: node, attribute: Attributes.Node.layoutedPos),
            let size = try? get(node: node, attribute: Attributes.Node.layoutedSize)
        else { return nil }
        return VRect(center: centre, size: size)
    }
}

/// The nodes' boxes by the column Graphviz put them in. It centres a column's
/// nodes on each other, which is how one is recognised.
private struct LayoutColumns {
    let boxes: [Node: VRect]
    private let columns: [[Node]]
    /// The boxes in a node's column, its own included.
    private let columnBoxes: [Node: [VRect]]
    /// Where a line meets a node: halfway up its side, or on its underline.
    private let lineHeights: [Node: Double]

    init(of graph: VGraph) {
        var boxes: [Node: VRect] = [:]
        var lineHeights: [Node: Double] = [:]
        for node in graph.nodes {
            guard let box = graph.layoutedBox(of: node) else { continue }
            let underline = (try? graph.get(node: node, attribute: Attributes.Node.style))?.underlineWidth
            boxes[node] = box
            lineHeights[node] = underline.map { box.maxY - $0 / 2 } ?? box.midY
        }
        let sorted = boxes.map { (node: $0.key, x: $0.value.midX) }.sorted { $0.x < $1.x }
        var columns: [[Node]] = []
        var last = -Double.infinity
        for (node, x) in sorted {
            if x - last < 1 { columns[columns.count - 1].append(node) } else { columns.append([node]) }
            last = x
        }
        self.init(boxes: boxes, columns: columns, lineHeights: lineHeights)
    }

    private init(boxes: [Node: VRect], columns: [[Node]], lineHeights: [Node: Double]) {
        self.boxes = boxes
        self.columns = columns
        self.lineHeights = lineHeights
        columnBoxes = columns.reduce(into: [:]) { result, column in
            let together = column.compactMap { boxes[$0] }
            for node in column { result[node] = together }
        }
    }

    /// `movable` nodes moved within their columns to the edge that faces `centre`,
    /// so that what is equally far out starts at the same place, however long it is.
    func linedUp(_ movable: Set<Node>, towards centre: Node) -> LayoutColumns {
        guard let middle = boxes[centre]?.midX else { return self }
        let moved = columns.reduce(into: boxes) { result, column in
            let together = column.compactMap { boxes[$0] }
            guard let left = together.map({ $0.minX }).min(), let right = together.map({ $0.maxX }).max() else { return }
            for node in column where movable.contains(node) {
                guard let box = boxes[node] else { continue }
                let x = box.midX > middle ? left : right - box.width
                result[node] = VRect(x: x, y: box.y, width: box.width, height: box.height)
            }
        }
        return LayoutColumns(boxes: moved, columns: columns, lineHeights: lineHeights)
    }

    /// One bend, arriving level so that it runs on into an underline. It keeps to
    /// the gap between the columns wherever a neighbour is in its way.
    func path(from: Node, to: Node) -> [VPoint]? {
        guard let source = boxes[from], let target = boxes[to], let startY = lineHeights[from], let endY = lineHeights[to]
        else { return nil }
        // x is measured the way the line runs, so that both sides are the same case.
        let outwards = target.midX > source.midX ? 1.0 : -1.0
        func near(_ box: VRect) -> Double { min(outwards * box.minX, outwards * box.maxX) }
        func far(_ box: VRect) -> Double { max(outwards * box.minX, outwards * box.maxX) }
        func alongside(_ node: Node) -> [VRect] {
            (columnBoxes[node] ?? []).filter { $0.maxY > min(startY, endY) && $0.minY < max(startY, endY) }
        }

        let start = VPoint(x: far(source), y: startY)
        let end = VPoint(x: near(target), y: endY)
        let bendsFrom = alongside(from).map { far($0) }.reduce(start.x, max)
        let bendsTo = alongside(to).map { near($0) }.reduce(end.x, min)
        guard bendsTo > bendsFrom else { return nil }

        let (first, last) = (VPoint(x: bendsFrom, y: startY), VPoint(x: bendsTo, y: endY))
        let corner = VPoint(x: (bendsFrom + bendsTo) / 2, y: endY)
        let bend = [between(first, corner, 2.0 / 3), between(last, corner, 2.0 / 3), last]
        let path =
            [start] + (first == start ? [] : straight(start, first)) + bend + (last == end ? [] : straight(last, end))
        return path.map { VPoint(x: outwards * $0.x, y: $0.y) }
    }

    private func straight(_ a: VPoint, _ b: VPoint) -> [VPoint] {
        [between(a, b, 1.0 / 3), between(a, b, 2.0 / 3), b]
    }

    private func between(_ a: VPoint, _ b: VPoint, _ part: Double) -> VPoint { a + (b - a) * part }
}

extension EdgeLayoutData {
    fileprivate var isBareLine: Bool {
        !splinePoints.isEmpty && arrowHead == nil && arrowTail == nil && label == nil && headLabel == nil && tailLabel == nil
    }

    fileprivate func following(_ path: [VPoint]) -> EdgeLayoutData {
        EdgeLayoutData(splinePoints: path, color: color, style: style, penwidth: penwidth)
    }
}
