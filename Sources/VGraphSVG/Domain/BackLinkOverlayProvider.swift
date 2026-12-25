import VGraph

/// The numbered [[Loop marker]] on each [[Back link]] (ADR-0042). The line itself
/// is styled like any edge, before layout.
public struct BackLinkOverlayProvider: NotationOverlayProvider {
    public let notationName: String

    public init(_ notationName: String) { self.notationName = notationName }

    public func renderBetweenNodesAndLabel(ctx: RenderContext) throws(VError) -> VSVGNode {
        let color = SemanticColor.backLink.resolve(darkMode: ctx.darkMode)
        let page = SemanticColor.page.resolve(darkMode: ctx.darkMode)
        return .fragment(markers(in: ctx.graph).map { $0.svg(color: color, background: page) })
    }

    public func boundsContributions(graph: VGraph) -> [VRect] {
        markers(in: graph).map { LoopMarkerDrawing.box(around: $0.center) }
    }

    public func hoverStyleRules(graph: VGraph) -> String {
        let links = markedLinks(in: graph)
        guard !links.isEmpty else { return "" }
        let edgesOfLoop = Self.edgesByLoop(in: graph)
        return links.map { edge, number in
            let lit = edgesOfLoop[number] ?? []
            let id = Self.markerId(edge)
            return SVGBuilder.neighborGlowRule(
                scope: "svg:has(#\(SVGBuilder.cssEscapeIdent(id)):hover) ",
                edgeIds: lit.map { $0.id.id },
                nodeElementIds: lit.flatMap { [$0.from, $0.to] }.map { SVGElementId.displayNode($0, in: graph) },
                rawIds: [id])
        }.joined()
    }

    private static func markerId(_ edge: Edge) -> String { "back-link-\(edge.id.id)" }

    private func markedLinks(in graph: VGraph) -> [(edge: Edge, number: Int)] {
        guard graph.loopMarkers != .none else { return [] }
        var seen = Set<String>()
        return graph.edges.compactMap { edge in
            graph.backLinkNumber(of: edge.id).flatMap { number in
                seen.insert("\(edge.from.id)\u{1F}\(edge.to.id)").inserted ? (edge, number) : nil
            }
        }
    }

    private func markers(in graph: VGraph) -> [LoopMarkerDrawing] {
        let links = markedLinks(in: graph)
        guard !links.isEmpty else { return [] }
        let edgesOfLoop = Self.edgesByLoop(in: graph)
        var obstacles = SVGRenderQueries.collectNodeRects(graph: graph) + Self.labelRects(in: graph)
        return links.compactMap { edge, number in
            guard let layout = try? graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData),
                let place = Self.place(on: Self.samples(of: layout.splinePoints), avoiding: obstacles)
            else { return nil }
            obstacles.append(LoopMarkerDrawing.box(around: place.point))
            return LoopMarkerDrawing(
                id: Self.markerId(edge), center: place.point,
                clockwise: Self.turnsClockwise(from: place, around: edgesOfLoop[number] ?? [], in: graph), text: "\(number)",
                note: Self.note(on: number, in: graph))
        }
    }

    private static func note(on number: Int, in graph: VGraph) -> String {
        let closing = "Loop \(number) is drawn as closing here"
        return graph.loopNote(of: number).map { "\(closing). \($0)" } ?? closing
    }

    private static func labelRects(in graph: VGraph) -> [VRect] {
        graph.edges.compactMap { edge in
            guard let lines = try? graph.get(edge: edge.id, attribute: Attributes.Edge.wrappedText), !lines.isEmpty,
                let layout = try? graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData),
                let centre = layout.label?.position
            else { return nil }
            return VRect(center: centre, size: TextSizeEstimator.estimateSize(lines: lines, font: graph.font(of: edge)))
        }
    }

    private typealias Place = SVGRenderQueries.Place

    private static let samplesPerCurve = 12

    private static func samples(of spline: [VPoint]) -> [Place] {
        guard spline.count >= 4 else {
            guard let first = spline.first, let last = spline.last else { return [] }
            return [place(at: (first + last) * 0.5, heading: last - first)].compactMap { $0 }
        }
        return stride(from: 0, to: spline.count - 3, by: 3).flatMap { start in
            (0..<samplesPerCurve).compactMap { step in
                let p = Array(spline[start...(start + 3)])
                let t = (Double(step) + 0.5) / Double(samplesPerCurve)
                let u = 1 - t
                return place(
                    at: SVGRenderQueries.bezier(p[0], p[1], p[2], p[3], at: t),
                    heading: (p[1] - p[0]) * (u * u) + (p[2] - p[1]) * (2 * u * t) + (p[3] - p[2]) * (t * t))
            }
        }
    }

    private static func place(at point: VPoint, heading: VPoint) -> Place? {
        heading.length > 0 ? Place(point: point, direction: heading * (1 / heading.length)) : nil
    }

    private static let sideSteps = [0.0, 8, -8, 16, -16, 24, -24, 32, -32]

    private static func place(on samples: [Place], avoiding obstacles: [VRect]) -> Place? {
        let middle = samples.count / 2
        let outwards = samples.indices.sorted { (abs($0 - middle), $0) < (abs($1 - middle), $1) }.map { samples[$0] }
        for step in sideSteps {
            for sample in outwards {
                let point = sample.point(at: VPoint(x: 0, y: step))
                let marker = LoopMarkerDrawing.box(around: point)
                if !obstacles.contains(where: { marker.intersects($0) }) {
                    return Place(point: point, direction: sample.direction)
                }
            }
        }
        return outwards.first
    }

    /// The rest of the loop lies to the right of the back link when it turns clockwise.
    private static func turnsClockwise(from place: Place, around loop: [Edge], in graph: VGraph) -> Bool {
        let nodes = loop.flatMap { [$0.from, $0.to] }.uniqued()
        let centres = nodes.compactMap { try? graph.get(node: $0, attribute: Attributes.Node.layoutedPos) }
        return centres.reduce(0.0) { $0 + place.offset(of: $1).y } >= 0
    }

    private static func edgesByLoop(in graph: VGraph) -> [Int: [Edge]] {
        graph.edges.reduce(into: [:]) { result, edge in
            for number in graph.loopNumbers(of: edge.id) { result[number, default: []].append(edge) }
        }
    }
}
