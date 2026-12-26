// What both SVG backends read out of a laid-out graph. ADR-0015 accepts two
// *rendering* backends; nothing here emits markup, so one copy serves both and
// the string path and the IR path cannot drift on what they think the graph says.

import VGraph

enum SVGRenderQueries {

    /// An accumulator, not a `VRect`: overlay contributions are folded in by
    /// widening min/max, so an untouched box has to start at ±infinity for the
    /// first contribution to win.
    struct Bounds {
        var minX: Double = Double.infinity
        var minY: Double = Double.infinity
        var maxX: Double = -Double.infinity
        var maxY: Double = -Double.infinity

        mutating func include(_ rect: VRect) {
            minX = min(minX, rect.minX)
            minY = min(minY, rect.minY)
            maxX = max(maxX, rect.maxX)
            maxY = max(maxY, rect.maxY)
        }
    }

    /// Reads the root graph's bounding box, populated by the layout step from
    /// Graphviz's top-level `bb` (which already encloses every drawn element:
    /// nodes, edge splines, arrowheads, labels, clusters). Loop markers,
    /// which the renderer adds itself, are folded in by the caller.
    static func calculateBounds(graph: VGraph) -> Bounds {
        var bounds = Bounds()
        let rootGrp = Group.root
        if let rootBounds = try? graph.get(group: rootGrp, attribute: Attributes.Group.layoutedBounds),
            rootBounds != VRect.zero
        {
            bounds.minX = rootBounds.minX
            bounds.minY = rootBounds.minY
            bounds.maxX = rootBounds.maxX
            bounds.maxY = rootBounds.maxY
        }
        return bounds
    }

    /// Resolved here because this is the last place holding the graph, and only
    /// the graph knows whether a name means the notation's artwork or a built-in.
    static func collectIcons(from graph: VGraph) -> [String: IconArtwork] {
        var icons: [String: IconArtwork] = [:]
        var styles: [NodeStyleLayout] = []
        for nodeType in graph.usedNodeTypes {
            if let style = try? graph.get(nodeType: nodeType, attribute: Attributes.Node.style) {
                styles.append(style)
            }
        }
        // A node's own style (an Equals node painted by its evaluation) can name icons
        // its type's style does not.
        for node in graph.nodes {
            if let style = try? graph.get(node: node, attribute: Attributes.Node.style) {
                styles.append(style)
            }
        }
        for style in styles {
            for name in style.extractIcons() {
                icons[name] = graph.artwork(forIcon: name) ?? .missing
            }
        }
        return icons
    }

    static func collectNodeRects(graph: VGraph) -> [VRect] {
        graph.nodes.compactMap { nodeRect($0, in: graph) }
    }

    static func nodeRect(_ node: Node, in graph: VGraph) -> VRect? {
        guard let pos = try? graph.get(node: node, attribute: Attributes.Node.layoutedPos) else { return nil }
        let size: VSize = (try? graph.get(node: node, attribute: Attributes.Node.layoutedSize)) ?? .zero
        return VRect(center: pos, size: size)
    }

    static func groupRect(_ group: Group, in graph: VGraph) -> VRect? {
        guard let bounds = try? graph.get(group: group, attribute: Attributes.Group.layoutedBounds), bounds != .zero
        else { return nil }
        return bounds
    }

    /// Each group's border as four strips, one per side, so the watermark may sit
    /// inside a group or outside it, but never across its border.
    static func collectGroupBorderRects(graph: VGraph) -> [VRect] {
        graph.groups.flatMap { group -> [VRect] in
            guard let bounds = groupRect(group, in: graph) else { return [] }
            let width =
                (try? graph.get(group: group, attribute: Attributes.Group.borderWidth))
                ?? Attributes.Group.borderWidth.defaultValue
            let half = max(width, 1) / 2
            return [
                VRect(x: bounds.minX - half, y: bounds.minY - half, width: bounds.width + 2 * half, height: 2 * half),
                VRect(x: bounds.minX - half, y: bounds.maxY - half, width: bounds.width + 2 * half, height: 2 * half),
                VRect(x: bounds.minX - half, y: bounds.minY - half, width: 2 * half, height: bounds.height + 2 * half),
                VRect(x: bounds.maxX - half, y: bounds.minY - half, width: 2 * half, height: bounds.height + 2 * half),
            ]
        }
    }

    /// For reading once and sharing: every read parses the layout from its text.
    static func edgeLayouts(in graph: VGraph, keepSet: Set<Edge>?) -> [Edge.Id: EdgeLayoutData] {
        graph.edges.reduce(into: [:]) { layouts, edge in
            if let keepSet, !keepSet.contains(edge) { return }
            layouts[edge.id] = try? graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData)
        }
    }

    static func collectEdgeRects(
        graph: VGraph, layouts: [Edge.Id: EdgeLayoutData], nodes: [VRect], keepSet: Set<Edge>?
    ) -> [VRect] {
        graph.edges.flatMap { edge -> [VRect] in
            if let keepSet, !keepSet.contains(edge) { return [] }
            let layout = layouts[edge.id]
            let badge = badgeAnchor(for: edge, layout: layout, in: graph).flatMap {
                VSVGURLBadge.rect(url: graph.url(of: .edge(edge.id)), center: $0)
            }
            guard let layout, !layout.splinePoints.isEmpty else {
                return straightLineRects(of: edge, in: graph) + [badge].compactMap { $0 }
            }
            let arrowheads = drawnArrowheads(of: edge, layout: layout, in: graph).map { box(of: $0.head.shape) }
            let labels = [
                edgeLabelRect(of: edge, layout: layout, in: graph),
                endLabel(at: .from, of: layout, clearOf: nodes).map(endLabelRect),
                endLabel(at: .to, of: layout, clearOf: nodes).map(endLabelRect),
            ]
            return lineRects(along: layout.drawnLine(), width: layout.penwidth ?? 1)
                + (arrowheads + labels + [badge]).compactMap { $0 }
        }
    }

    /// Many small boxes, so the watermark may sit inside a curve but not on it.
    static func lineRects(along points: [VPoint], width: Double) -> [VRect] {
        let half = max(width, 1) / 2
        return zip(points, points.dropFirst()).map { from, to in
            VRect(
                minX: min(from.x, to.x) - half, minY: min(from.y, to.y) - half,
                maxX: max(from.x, to.x) + half, maxY: max(from.y, to.y) + half)
        }
    }

    private static func straightLineRects(of edge: Edge, in graph: VGraph) -> [VRect] {
        guard let (from, to) = straightLine(of: edge, in: graph) else { return [] }
        let pieces = 24
        return lineRects(along: (0...pieces).map { from + (to - from) * (Double($0) / Double(pieces)) }, width: 1)
    }

    /// The fallback for an edge Graphviz gave no route.
    static func straightLine(of edge: Edge, in graph: VGraph) -> (from: VPoint, to: VPoint)? {
        guard let from = try? graph.get(node: edge.from, attribute: Attributes.Node.layoutedPos),
            let to = try? graph.get(node: edge.to, attribute: Attributes.Node.layoutedPos)
        else { return nil }
        return (from, to)
    }

    static func edgeLabelRect(of edge: Edge, layout: EdgeLayoutData, in graph: VGraph) -> VRect? {
        guard let centre = layout.label?.position,
            let lines = try? graph.get(edge: edge.id, attribute: Attributes.Edge.wrappedText), !lines.isEmpty
        else { return nil }
        return VRect(center: centre, size: TextSizeEstimator.estimateSize(lines: lines, font: graph.font(of: edge)))
    }

    static func drawnArrowheads(
        of edge: Edge, layout: EdgeLayoutData, in graph: VGraph
    ) -> [(head: ArrowHeadData, end: VPoint)] {
        guard let first = layout.splinePoints.first, let last = layout.splinePoints.last else { return [] }
        let dir = (try? graph.get(edge: edge.id, attribute: Attributes.Edge.dir)) ?? .forward
        let atHead = dir.pointsAtHead ? layout.arrowHead.map { (head: $0, end: last) } : nil
        let atTail = dir.pointsAtTail ? layout.arrowTail.map { (head: $0, end: first) } : nil
        return [atHead, atTail].compactMap { $0 }
    }

    /// A curve lies within the box around its control points.
    private static func box(of shape: Shape) -> VRect? {
        switch shape {
        case .circle(let center, let radius):
            return VRect(center: center, size: VSize(width: 2 * radius, height: 2 * radius))
        case .ellipse(let center, let radiusX, let radiusY):
            return VRect(center: center, size: VSize(width: 2 * radiusX, height: 2 * radiusY))
        case .polygon(let points), .spline(let points):
            guard let first = points.first else { return nil }
            return points.reduce(VRect(origin: first, size: .zero)) { box, point in
                VRect(
                    minX: min(box.minX, point.x), minY: min(box.minY, point.y),
                    maxX: max(box.maxX, point.x), maxY: max(box.maxY, point.y))
            }
        }
    }

    static func collectNodeAndGroupBadgeRects(graph: VGraph) -> [VRect] {
        let onNodes = graph.nodes.compactMap { node -> VRect? in
            guard let url = graph.url(of: .node(node)), let box = nodeRect(node, in: graph) else { return nil }
            return VSVGURLBadge.rect(url: url, center: VSVGURLBadge.center(onNode: box))
        }
        let onGroups = graph.groups.compactMap { group -> VRect? in
            guard let url = graph.url(of: .group(group)), let box = groupRect(group, in: graph) else { return nil }
            return VSVGURLBadge.rect(url: url, center: VSVGURLBadge.center(onGroup: box))
        }
        return onNodes + onGroups
    }

    /// Every label drawn for a group, the diagram's own included, so watermark
    /// placement can keep clear of them.
    static func collectGroupLabelRects(graph: VGraph) -> [VRect] {
        let groupLabels = graph.groups.compactMap { VSVGGroup.labelRect(of: $0, in: graph) }
        guard let graphLabel = graphLabelRect(graph: graph) else { return groupLabels }
        return [graphLabel] + groupLabels
    }

    // The diagram's label is drawn at Graphviz's label position (renderGraphLabel);
    // `graph.groups` leaves the root out, so it is collected on its own.
    private static func graphLabelRect(graph: VGraph) -> VRect? {
        let root = Group.root
        guard let labelPos = try? graph.get(group: root, attribute: Attributes.Group.labelLayoutedPos),
            labelPos != VPoint.zero,
            let labelSize = try? graph.get(group: root, attribute: Attributes.Group.labelLayoutedSize),
            labelSize != VSize.zero
        else { return nil }
        return VRect(center: labelPos, size: labelSize)
    }

    /// `nil` when the overlay filtered nothing out, which lets the caller take
    /// the plain path and skip a set lookup per element — the common case, since
    /// most notations filter nothing.
    static func keepSet<Element: Hashable>(
        _ all: Set<Element>, filteredTo kept: Set<Element>
    ) -> Set<Element>? {
        kept.count == all.count ? nil : kept
    }

    static func badgeAnchor(for edge: Edge, layout: EdgeLayoutData?, in graph: VGraph) -> VPoint? {
        if let points = layout?.splinePoints, !points.isEmpty {
            return points[points.count / 2]
        }
        return straightLine(of: edge, in: graph).map { ($0.from + $0.to) * 0.5 }
    }

    /// Graphviz B-splines carry 3n+1 control points: point 0 is the start, then
    /// groups of 3 per cubic Bezier segment.
    static func splinePath<Logger: ForLogMessages>(_ points: [VPoint], logger: Logger) -> String {
        guard points.count >= 4 else { return "" }
        guard (points.count - 1) % 3 == 0 else {
            logger.warn("[EdgeRenderer] Invalid B-spline point count: \(points.count), expected 3n+1")
            return ""
        }
        return bezierPath(points)
    }

    static func bezierPath(_ points: [VPoint]) -> String {
        var svgPath = "M \(points[0].x) \(points[0].y)"
        var i = 1
        while i + 2 < points.count {
            let cp1 = points[i]
            let cp2 = points[i + 1]
            let end = points[i + 2]
            svgPath += " C \(cp1.x) \(cp1.y), \(cp2.x) \(cp2.y), \(end.x) \(end.y)"
            i += 3
        }
        return svgPath
    }
}
