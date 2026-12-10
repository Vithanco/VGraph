import VGraph

public enum VSVGEdge {

    static func renderShape(_ shape: Shape, color: VColor) -> VSVGNode {
        switch shape {
        case .circle(let center, let radius):
            return VSVGBuilder.circle(
                cx: center.x, cy: center.y, r: radius,
                style: VShapeStyle(fill: color, stroke: color, strokeWidth: 1))

        case .ellipse(let center, let radiusX, let radiusY):
            return VSVGBuilder.ellipse(
                cx: center.x, cy: center.y, rx: radiusX, ry: radiusY,
                style: VShapeStyle(fill: color, stroke: color, strokeWidth: 1))

        case .polygon(let points):
            let polygonPoints = points.map { "\($0.x),\($0.y)" }.joined(separator: " ")
            return VSVGBuilder.polygon(points: polygonPoints, style: VShapeStyle(fill: color, stroke: color, strokeWidth: 1))

        case .spline(let controlPoints):
            guard controlPoints.count >= 4 else {
                let polygonPoints = controlPoints.map { "\($0.x),\($0.y)" }.joined(separator: " ")
                return VSVGBuilder.polygon(
                    points: polygonPoints, style: VShapeStyle(fill: color, stroke: color, strokeWidth: 1))
            }

            let start = controlPoints[0]
            var pathData = "M \(start.x) \(start.y)"
            var i = 1
            while i + 2 < controlPoints.count {
                let cp1 = controlPoints[i]
                let cp2 = controlPoints[i + 1]
                let end = controlPoints[i + 2]
                pathData += " C \(cp1.x) \(cp1.y), \(cp2.x) \(cp2.y), \(end.x) \(end.y)"
                i += 3
            }
            pathData += " Z"

            return VSVGBuilder.path(d: pathData, style: VShapeStyle(fill: color, stroke: color, strokeWidth: 1))
        }
    }

    /// Drawn around `anchor`, the end of the line it sits on, and moved there by
    /// `transform`, so a re-layout carries it along with the line. Only its
    /// place glides: a head that turns takes its new direction at once.
    static func renderShape(_ shape: Shape, color: VColor, anchoredAt anchor: VPoint) -> VSVGNode {
        guard case .element(let tag, let attributes, let children) = renderShape(shape.relative(to: anchor), color: color)
        else { return .empty }
        return .element(
            tag, attributes + [VSVGAttribute("transform", VSVGBuilder.translate(x: anchor.x, y: anchor.y))],
            children)
    }

    /// Graphviz is asked only where the label goes: its text comes back padded.
    static func renderEdgeLabel(of edge: Edge, centredAt centre: VPoint?, in graph: VGraph, darkMode: Bool) -> VSVGNode {
        guard let centre, let lines = try? graph.get(edge: edge.id, attribute: Attributes.Edge.wrappedText),
            let first = lines.first
        else { return .empty }
        let font = graph.font(of: edge)
        let color = SemanticColor.ink2.resolve(darkMode: darkMode)
        let lineHeight = font.size * 1.2
        let baseline = VPoint(
            x: centre.x, y: centre.y - lineHeight * Double(lines.count - 1) / 2 + font.size * 0.35)
        guard lines.count > 1 else {
            return VSVGBuilder.text(at: baseline, content: first, font: font, color: color, fontStyle: "italic")
        }
        return VSVGBuilder.multilineText(
            at: baseline, lines: lines, font: font, color: color, lineHeight: lineHeight, fontStyle: "italic")
    }

    static func renderEdgeEndLabel(_ label: LabelData?, darkMode: Bool) -> VSVGNode {
        guard let label else { return .empty }
        return VSVGBuilder.text(
            at: label.position, content: label.text, font: SVGRenderQueries.endLabelFont,
            color: SemanticColor.edgeBold.resolve(darkMode: darkMode), anchor: "middle",
            fontWeight: 700)
    }

    /// Radius of an [[Edge end]] handle. One circle serves as both the ring and
    /// the hit target — it is mouse-and-pen only (a finger has no hover to
    /// summon it with), so it needs no touch-sized target.
    static let endHandleRadius = 7.0

    /// The grab handle for one end, or `.empty` where the end must not be
    /// dragged. Anchored on the spline's own endpoint, which Graphviz emits
    /// tail-to-head regardless of `dir` — so `first` is the `from` end and
    /// `last` the `to` end, whatever mark the notation draws there (ADR-0021).
    ///
    /// **No handle on a folded group's box.** Folding redirects the edge onto
    /// the box and keeps its id, so the end drawn there stands in for a node
    /// inside; dragging it off works, but `edgeEndpointIsGroup` means it can
    /// never be dropped back. An end you cannot drop back on is an end you
    /// cannot drag off.
    static func renderEndHandle(
        graph: VGraph, edge: Edge, end: VEdgeEnd, at point: VPoint, color: VColor, darkMode: Bool
    ) -> VSVGNode {
        let node = end == .from ? edge.from : edge.to
        guard !graph.isFoldedStandIn(node) else { return .empty }

        return .element(
            .circle,
            [
                VSVGAttribute("class", SVGElementId.edgeEndClass),
                VSVGAttribute(SVGElementId.edgeEndEdgeAttribute, edge.id.id),
                VSVGAttribute(SVGElementId.edgeEndSideAttribute, SVGElementId.edgeEndSide(end)),
                VSVGAttribute("cx", VSVGBuilder.number(point.x)),
                VSVGAttribute("cy", VSVGBuilder.number(point.y)),
                VSVGAttribute("r", VSVGBuilder.number(endHandleRadius)),
                VSVGAttribute("fill", SemanticColor.edgeEndFill.resolve(darkMode: darkMode).hexString),
                VSVGAttribute("stroke", color.hexString),
                VSVGAttribute("stroke-width", "2"),
            ])
    }

    public static func render<Logger: ForLogMessages>(
        graph: VGraph, darkMode: Bool, logger: Logger, keepSet: Set<Edge>? = nil,
        interactive: Bool = false
    ) -> VSVGNode {
        var edges: [VSVGNode] = []
        var drawnBetween: [String: Int] = [:]

        for edge in graph.edges {
            if let keep = keepSet, !keep.contains(edge) { continue }
            // Counted before anything can skip the edge, so that a parallel
            // edge keeps its key whether or not its twin is drawn.
            let ends = "\(edge.from.id)>\(edge.to.id)"
            let nth = (drawnBetween[ends] ?? 0) + 1
            drawnBetween[ends] = nth
            let key = interactive ? (nth == 1 ? ends : "\(ends)#\(nth)") : nil

            let edgeLayout = try? graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData)
            var children: [VSVGNode] = []

            if let layout = edgeLayout, !layout.splinePoints.isEmpty {
                let svgPath = SVGRenderQueries.splinePath(layout.splinePoints, logger: logger)
                let edgeFallback = SemanticColor.edge.resolve(darkMode: darkMode)
                let strokeColor: VColor
                if let arrowHeadColor = layout.arrowHead?.color {
                    strokeColor = SVGThemeColor.edge(arrowHeadColor, darkMode: darkMode)
                } else if let colorStr = layout.color {
                    strokeColor = SVGThemeColor.edge(colorStr, darkMode: darkMode)
                } else {
                    strokeColor = edgeFallback
                }

                let strokeWidth = layout.penwidth ?? 1.0

                var strokeDashArray: String? = nil
                if let style = layout.style {
                    switch style.lowercased() {
                    case "dashed": strokeDashArray = "5,5"
                    case "dotted": strokeDashArray = "2,2"
                    default: strokeDashArray = nil
                    }
                }

                children.append(
                    VSVGBuilder.path(
                        d: svgPath,
                        style: VShapeStyle(stroke: strokeColor, strokeWidth: strokeWidth, strokeDashArray: strokeDashArray)))

                let dir = (try? graph.get(edge: edge.id, attribute: Attributes.Edge.dir))?.lowercased() ?? "forward"
                let drawHead = (dir == "forward" || dir == "both")
                let drawTail = (dir == "back" || dir == "both")

                if drawHead, let arrowHead = layout.arrowHead, let end = layout.splinePoints.last {
                    children.append(
                        renderShape(
                            arrowHead.shape, color: SVGThemeColor.edge(arrowHead.color, darkMode: darkMode),
                            anchoredAt: end))
                }
                if drawTail, let arrowTail = layout.arrowTail, let start = layout.splinePoints.first {
                    children.append(
                        renderShape(
                            arrowTail.shape, color: SVGThemeColor.edge(arrowTail.color, darkMode: darkMode),
                            anchoredAt: start))
                }

                children.append(renderEdgeLabel(of: edge, centredAt: layout.label?.position, in: graph, darkMode: darkMode))
                children.append(renderEdgeEndLabel(SVGRenderQueries.endLabel(at: .to, of: edge, in: graph), darkMode: darkMode))
                children.append(renderEdgeEndLabel(SVGRenderQueries.endLabel(at: .from, of: edge, in: graph), darkMode: darkMode))

                // Last, so a handle sits above the line and the mark it overlaps.
                if interactive, let first = layout.splinePoints.first,
                    let last = layout.splinePoints.last
                {
                    children.append(
                        renderEndHandle(
                            graph: graph, edge: edge, end: .from, at: first, color: strokeColor,
                            darkMode: darkMode))
                    children.append(
                        renderEndHandle(
                            graph: graph, edge: edge, end: .to, at: last, color: strokeColor,
                            darkMode: darkMode))
                }
            } else {
                logger.warn("[EdgeRenderer] Edge \(edge.id): Using fallback straight line")
                if let fromPos = try? graph.get(node: edge.from, attribute: Attributes.Node.layoutedPos),
                    let toPos = try? graph.get(node: edge.to, attribute: Attributes.Node.layoutedPos)
                {
                    children.append(
                        VSVGBuilder.path(
                            d: "M \(fromPos.x) \(fromPos.y) L \(toPos.x) \(toPos.y)",
                            style: VShapeStyle(stroke: SemanticColor.edge.resolve(darkMode: darkMode), strokeWidth: 1)))
                }
            }

            // Guarded, not just appended: an edge with neither a layout nor a badge
            // has to stay absent, and an array holding one `.empty` is not empty.
            if let anchor = SVGRenderQueries.badgeAnchor(for: edge, layout: edgeLayout, in: graph) {
                let badge = VSVGURLBadge.render(
                    url: graph.url(of: .edge(edge.id)), centerX: anchor.x, centerY: anchor.y, darkMode: darkMode)
                if !badge.isEmpty { children.append(badge) }
            }

            if !children.isEmpty {
                let drawn =
                    graph.bundledEdgeIds(of: edge.id).isEmpty
                    ? VSVGBuilder.group(
                        id: SVGElementId.edge(edge.id.id), cssClass: SVGElementId.edgeClass, children: children)
                    : renderBundle(edge, in: graph, children: children)
                edges.append(keyed(drawn, by: key))
            }
        }

        logger.log("[EdgeRenderer] Rendered \(graph.edges.count) edges")
        return .fragment(edges)
    }

    private static func keyed(_ node: VSVGNode, by key: String?) -> VSVGNode {
        guard let key, case .element(let tag, let attributes, let children) = node else { return node }
        return .element(tag, attributes + [VSVGAttribute(SVGElementId.keyAttribute, key)], children)
    }

    /// Its members on hover, and what it unfolds on right-click, because a bundle
    /// has no label, type or ends of its own to act on (ADR-0027).
    private static func renderBundle(_ edge: Edge, in graph: VGraph, children: [VSVGNode]) -> VSVGNode {
        let members: String = (try? graph.get(edge: edge.id, attribute: Attributes.Edge.bundleMembers)) ?? ""
        let unfolds = [edge.from, edge.to].filter { SVGElementId.isFoldedGroup($0, in: graph) }.map { $0.id }
        return .element(
            .g,
            [
                VSVGAttribute("id", SVGElementId.edge(edge.id.id)),
                VSVGAttribute("class", "\(SVGElementId.edgeClass) \(SVGElementId.edgeBundleClass)"),
                VSVGAttribute(SVGElementId.unfoldsAttribute, unfolds.joined(separator: " ")),
            ],
            [.element(.title, [], [.text(members)])] + children)
    }
}

extension Shape {
    fileprivate func relative(to origin: VPoint) -> Shape {
        switch self {
        case .circle(let center, let radius):
            return .circle(center: center - origin, radius: radius)
        case .ellipse(let center, let radiusX, let radiusY):
            return .ellipse(center: center - origin, radiusX: radiusX, radiusY: radiusY)
        case .polygon(let points):
            return .polygon(points: points.map { $0 - origin })
        case .spline(let controlPoints):
            return .spline(controlPoints: controlPoints.map { $0 - origin })
        }
    }
}
