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

    private static let markerSize: Double = 40.0

    // MARK: - Render slot (above nodes, beneath label)

    public func renderBetweenNodesAndLabel(ctx: RenderContext) throws(VError) -> VSVGNode {
        let markers = computeMarkers(graph: ctx.graph)
        guard !markers.isEmpty else { return .empty }

        let size = Self.markerSize
        let r = size * 0.43
        let sw = size * 0.055
        let ah = sw * 4.2
        let aw = sw * 3.2
        let fontSize = size * 0.44
        let textOffsetY = size * 0.16

        let color = SemanticColor.loopMarker.resolve(darkMode: ctx.darkMode).hexString

        let cos30 = 0.8660254037844387
        let sin30 = 0.5

        var children: [VSVGNode] = []
        for marker in markers {
            let cx = marker.center.x
            let cy = marker.center.y
            let clockwise = marker.clockwise

            let sx = clockwise ? cx + r * cos30 : cx - r * cos30
            let sy = cy + r * sin30
            let ex = cx
            let ey = cy - r
            let sweepFlag = clockwise ? 1 : 0

            // Tangent at top: CW → (1,0) so rotate −90°; CCW → (−1,0) so rotate +90°.
            let arrowRotDeg = clockwise ? -90.0 : 90.0
            let arrowTx = clockwise ? ex + ah : ex - ah
            let arrowTy = ey

            // Transparent hit disc so the whole circle (not just the thin arc) is
            // hoverable — the arc itself is `fill="none"` and would ignore the centre.
            let hitDisc: VSVGNode = .element(
                .circle,
                [
                    VSVGAttribute("cx", "\(cx)"), VSVGAttribute("cy", "\(cy)"), VSVGAttribute("r", "\(r)"),
                    VSVGAttribute("fill", "transparent"), VSVGAttribute("pointer-events", "all"),
                ])
            let arc: VSVGNode = .element(
                .path,
                [
                    VSVGAttribute("d", "M \(sx),\(sy) A \(r),\(r) 0 1,\(sweepFlag) \(ex),\(ey)"),
                    VSVGAttribute("fill", "none"), VSVGAttribute("stroke", color),
                    VSVGAttribute("stroke-width", "\(sw)"), VSVGAttribute("stroke-linecap", "round"),
                ])
            let arrow: VSVGNode = .element(
                .g,
                [VSVGAttribute("transform", "translate(\(arrowTx),\(arrowTy)) rotate(\(arrowRotDeg))")],
                [
                    .element(
                        .path,
                        [
                            VSVGAttribute("d", "M 0,0 L \(-aw / 2),\(-ah) L \(aw / 2),\(-ah) Z"),
                            VSVGAttribute("fill", color),
                        ])
                ])
            // Its own font-family, not `VFont.svgName`: the marker letter asks
            // for bare "DM Sans, sans-serif" where node labels quote the family.
            let letter: VSVGNode = .element(
                .text,
                [
                    VSVGAttribute("x", "\(cx)"), VSVGAttribute("y", "\(cy + textOffsetY)"),
                    VSVGAttribute("text-anchor", "middle"),
                    VSVGAttribute("font-family", "DM Sans, sans-serif"),
                    VSVGAttribute("font-size", "\(fontSize)"), VSVGAttribute("font-weight", "800"),
                    VSVGAttribute("fill", color),
                ],
                [.text(marker.letter)])

            children.append(
                .element(
                    .g,
                    [VSVGAttribute("id", marker.id), VSVGAttribute("class", "loop-indicator")],
                    (marker.note.map { [VSVGNode.element(.title, [], [.text($0)])] } ?? [])
                        + [hitDisc, arc, arrow, letter]))
        }
        return .fragment(children)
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
        let markers = computeMarkers(graph: graph)
        let size = Self.markerSize
        return markers.map { marker in
            VRect(
                x: marker.center.x - size / 2,
                y: marker.center.y - size / 2,
                width: size,
                height: size
            )
        }
    }

    // MARK: - Private marker model + computation

    private struct LoopMarker {
        let clockwise: Bool
        let letter: String
        let center: VPoint
        let id: String
        /// A tooltip, for a marker whose letter needs explaining.
        let note: String?
    }

    /// Compute loop markers for the graph's cycles. Returns empty for
    /// graphs with no cycles (or no styled cycles).
    private func computeMarkers(graph: VGraph) -> [LoopMarker] {
        let loops = graph.loopsToMark
        var markers: [LoopMarker] = []
        var obstacles = SVGRenderQueries.collectNodeRects(graph: graph) + Self.polaritySignRects(graph: graph)

        for loop in loops {
            let direction = loop.loopDirection(in: graph)
            guard direction != .error else { continue }
            guard loop.loopStyle != .none else { continue }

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
            obstacles.append(Self.box(around: centroid))

            let clockwise: Bool
            switch direction {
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

            markers.append(
                LoopMarker(
                    clockwise: clockwise, letter: letter, center: centroid, id: Self.loopId(loop),
                    note: loop.ambiguousLinks.isEmpty
                        ? nil
                        : "Polarity unknown: \(loop.ambiguousLinks.joined(separator: ", ")) is drawn with both polarities"
                ))
        }
        return markers
    }

    private static func box(around center: VPoint) -> VRect {
        VRect(x: center.x - markerSize / 2, y: center.y - markerSize / 2, width: markerSize, height: markerSize)
    }

    private static func polaritySignRects(graph: VGraph) -> [VRect] {
        graph.edges.compactMap { edge in
            guard let sign = (try? graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData))?.headLabel
            else { return nil }
            let side = sign.fontSize ?? 13
            return VRect(x: sign.position.x - side / 2, y: sign.position.y - side / 2, width: side, height: side)
        }
    }

    /// The point nearest `preferred` whose marker box clears every obstacle,
    /// tried on a grid outwards. A loop's centroid can fall on a node or a
    /// sign; past three marker widths the marker would leave its loop, so it
    /// stays put instead.
    private static func freeSpot(near preferred: VPoint, avoiding obstacles: [VRect]) -> VPoint {
        let step = markerSize / 4
        let reach = 12
        var offsets: [(dx: Int, dy: Int, distance: Int)] = []
        for dy in -reach...reach {
            for dx in -reach...reach where dx * dx + dy * dy <= reach * reach {
                offsets.append((dx: dx, dy: dy, distance: dx * dx + dy * dy))
            }
        }
        offsets.sort { ($0.distance, $0.dy, $0.dx) < ($1.distance, $1.dy, $1.dx) }
        let candidates: [VPoint] = offsets.map { offset in
            VPoint(x: preferred.x + Double(offset.dx) * step, y: preferred.y + Double(offset.dy) * step)
        }
        return candidates.first { candidate in
            let marker = box(around: candidate)
            return !obstacles.contains { obstacle in
                min(marker.maxX, obstacle.maxX) > max(marker.minX, obstacle.minX)
                    && min(marker.maxY, obstacle.maxY) > max(marker.minY, obstacle.minY)
            }
        } ?? preferred
    }
}
