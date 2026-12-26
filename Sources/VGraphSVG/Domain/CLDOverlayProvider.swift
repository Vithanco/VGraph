////
////  CLDOverlayProvider.swift
////  VGraphSVG
////
////  Overlay for the Causal Loop Diagram notation. Renders the reinforcing/
////  balancing loop markers (R/B arcs with arrowheads) that mark each
////  detected cycle's rotation direction.
////

import VGraph

public struct CLDOverlayProvider: NotationOverlayProvider {

    public init() {}

    public var notationName: String { Notations.CausalLoopDiagram.id.id }

    // MARK: - Render slot (above nodes, beneath label)

    public func renderBetweenNodesAndLabel(ctx: RenderContext) throws(VError) -> VSVGNode {
        let markers = computeMarkers(graph: ctx.graph)
        guard !markers.isEmpty else { return .empty }

        let color = SemanticColor.loopMarker.resolve(darkMode: ctx.darkMode)
        return .fragment(markers.map { $0.svg(color: color) })
    }

    // MARK: - Hover contribution

    public func hoverStyleRules(graph: VGraph) -> String {
        var rules = ""
        for loop in graph.loopsToMark where loop.loopStyle != .none {
            guard loop.loopDirection(in: graph) != .error else { continue }
            let markerId = Self.loopId(loop)
            rules += SVGBuilder.neighborGlowRule(
                scope: "svg:has(#\(SVGBuilder.cssEscapeIdent(markerId)):hover) ",
                edgeIds: loop.edges.map { $0.id.id },
                nodeElementIds: loop.nodes.map { SVGElementId.displayNode($0, in: graph) },
                rawIds: [markerId])
        }
        return rules
    }

    /// Content-derived so the drawn marker's `id` and its generated `:has(#…)`
    /// rule agree without depending on iteration order.
    private static func loopId(_ loop: FeedbackLoop) -> String {
        "loop-" + loop.edges.map { $0.id.id }.sorted().joined(separator: "-")
    }

    // MARK: - Bounds contribution

    /// Each marker gets a 40×40 box around its centroid folded into the
    /// viewbox so near-edge cycles aren't clipped (matches the pre-migration
    /// SVGRenderer behavior).
    public func boundsContributions(graph: VGraph) -> [VRect] {
        computeMarkers(graph: graph).map { LoopMarkerDrawing.box(around: $0.center) }
    }

    // MARK: - Marker computation

    /// Compute loop markers for the graph's cycles. Returns empty for
    /// graphs with no cycles (or no styled cycles).
    private func computeMarkers(graph: VGraph) -> [LoopMarkerDrawing] {
        let loops = graph.loopsToMark
        guard !loops.isEmpty else { return [] }
        var markers: [LoopMarkerDrawing] = []
        let nodes = SVGRenderQueries.collectNodeRects(graph: graph)
        var obstacles = nodes + Self.polaritySignRects(graph: graph, nodes: nodes)

        for loop in loops {
            let clockwise: Bool
            switch loop.loopDirection(in: graph) {
            case .clockwise: clockwise = true
            case .counterClockwise: clockwise = false
            case .error: continue
            }

            let letter: String
            switch loop.loopStyle {
            case .balancing: letter = "B"
            case .reinforcing: letter = "R"
            case .ambiguous: letter = "?"
            case .none: continue
            }

            var sumX = 0.0
            var sumY = 0.0
            var count = 0
            for node in loop.nodes {
                guard let pos: VPoint = try? graph.get(node: node, attribute: Attributes.Node.layoutedPos)
                else { continue }
                sumX += pos.x
                sumY += pos.y
                count += 1
            }
            guard count > 0 else { continue }

            let centroid = Self.freeSpot(
                near: VPoint(x: sumX / Double(count), y: sumY / Double(count)), avoiding: obstacles)
            obstacles.append(LoopMarkerDrawing.box(around: centroid))

            markers.append(
                LoopMarkerDrawing(
                    id: Self.loopId(loop), center: centroid, clockwise: clockwise, text: letter,
                    note: loop.ambiguousLinks.isEmpty
                        ? nil
                        : "Polarity unknown: \(loop.ambiguousLinks.joined(separator: ", ")) is drawn with both polarities"
                ))
        }
        return markers
    }

    private static func polaritySignRects(graph: VGraph, nodes: [VRect]) -> [VRect] {
        graph.edges.compactMap { edge in
            guard let layout = try? graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData) else { return nil }
            return SVGRenderQueries.endLabel(at: .to, of: layout, clearOf: nodes).map(SVGRenderQueries.endLabelRect)
        }
    }

    private static let gridOffsets: [(dx: Int, dy: Int)] = {
        let reach = 12
        let grid = (-reach...reach).flatMap { dy in (-reach...reach).map { dx in (dx: dx, dy: dy, distance: dx * dx + dy * dy) } }
        return grid.filter { $0.distance <= reach * reach }
            .sorted { ($0.distance, $0.dy, $0.dx) < ($1.distance, $1.dy, $1.dx) }
            .map { (dx: $0.dx, dy: $0.dy) }
    }()

    /// The point nearest `preferred` whose marker box clears every obstacle,
    /// tried on a grid outwards. A loop's centroid can fall on a node or a
    /// sign; past three marker widths the marker would leave its loop, so it
    /// stays put instead.
    private static func freeSpot(near preferred: VPoint, avoiding obstacles: [VRect]) -> VPoint {
        let step = LoopMarkerDrawing.size / 4
        let candidates = gridOffsets.lazy.map { offset in
            VPoint(x: preferred.x + Double(offset.dx) * step, y: preferred.y + Double(offset.dy) * step)
        }
        return candidates.first { candidate in
            let marker = LoopMarkerDrawing.box(around: candidate)
            return !obstacles.contains { marker.intersects($0) }
        } ?? preferred
    }
}
