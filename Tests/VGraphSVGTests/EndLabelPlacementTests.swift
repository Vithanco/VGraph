import TestSupport
import Testing

@testable import VGLanguage
@testable import VGraph
@testable import VGraphSVG

struct EndLabelPlacementTests {

    private let tailBox = VRect(x: 170, y: 185, width: 60, height: 30)
    private let headBox = VRect(x: 50, y: 85, width: 100, height: 30)

    /// Enters the head's bottom and leaves the tail's top-left corner, both at 45°.
    private let spline = [VPoint(x: 170, y: 185), VPoint(x: 150, y: 165), VPoint(x: 125, y: 140), VPoint(x: 110, y: 125)]

    private func laidOut(
        headLabel: LabelData? = nil, tailLabel: LabelData? = nil, tailBox: VRect? = nil, headBox: VRect? = nil,
        spline: [VPoint]? = nil, aside: VRect? = nil
    ) throws -> VGraph {
        var graph = try VGraphParser(logger: TestLogger()).parse(
            source: """
                vgraph g: CLD {
                    node tail: Stock "Tail";
                    node head: Stock "Head";
                    node aside: Stock "Aside";
                    edge tail -> head: same;
                }
                """)
        let boxes = [("tail", tailBox ?? self.tailBox), ("head", headBox ?? self.headBox)] + (aside.map { [("aside", $0)] } ?? [])
        for (name, box) in boxes {
            let node = Node(rawValue: name)
            graph = try graph.setting(
                node: node, attribute: Attributes.Node.layoutedPos(VPoint(x: box.x + box.width / 2, y: box.y + box.height / 2)))
            graph = try graph.setting(node: node, attribute: Attributes.Node.layoutedSize(box.size))
        }
        return try graph.setting(
            edge: graph.edges[0].id,
            attribute: Attributes.Edge.layoutData(
                EdgeLayoutData(splinePoints: spline ?? self.spline, headLabel: headLabel, tailLabel: tailLabel)))
    }

    private func edgeSVG(_ graph: VGraph) -> String {
        VSVGEdge.render(graph: graph, darkMode: false, logger: TestLogger()).render()
    }

    /// Points along the cubic Bézier segments Graphviz describes an edge with.
    private func curve(_ points: [VPoint]) -> [VPoint] {
        stride(from: 0, to: points.count - 1, by: 3).flatMap { i -> [VPoint] in
            let (p0, p1, p2, p3) = (points[i], points[i + 1], points[i + 2], points[i + 3])
            return (0...100).map { step in
                let t = Double(step) / 100
                let a = (1 - t) * (1 - t) * (1 - t)
                let b = 3 * (1 - t) * (1 - t) * t
                let c = 3 * (1 - t) * t * t
                let d = t * t * t
                return VPoint(
                    x: a * p0.x + b * p1.x + c * p2.x + d * p3.x, y: a * p0.y + b * p1.y + c * p2.y + d * p3.y)
            }
        }
    }

    @Test func aHeadLabelInsideItsNodeMovesClearOfIt() throws {
        let graph = try laidOut(headLabel: LabelData(text: "+", position: VPoint(x: 118, y: 113)))

        let drawn = try drawnPosition(of: "+", in: edgeSVG(graph))

        #expect(!signGlyphs(at: drawn).intersects(headBox))
    }

    @Test func aTailLabelInsideItsNodeMovesClearOfIt() throws {
        let graph = try laidOut(tailLabel: LabelData(text: "+", position: VPoint(x: 182, y: 197)))

        let drawn = try drawnPosition(of: "+", in: edgeSVG(graph))

        #expect(!signGlyphs(at: drawn).intersects(tailBox))
    }

    @Test func aLabelClearOfEveryNodeStaysWhereGraphvizPutIt() throws {
        let placed = VPoint(x: 150, y: 150)
        let graph = try laidOut(headLabel: LabelData(text: "+", position: placed))

        #expect(try drawnPosition(of: "+", in: edgeSVG(graph)) == placed)
    }

    /// Pushed straight out of the node, this label would land on its own line.
    @Test func aHeadLabelMovesBackAlongItsEdgeSoItKeepsItsDistanceFromTheLine() throws {
        let placed = VPoint(x: 118, y: 113)
        let graph = try laidOut(headLabel: LabelData(text: "+", position: placed))
        let end = spline[3]
        let along = spline[3] - spline[2]

        func distanceFromLine(_ point: VPoint) -> Double {
            let offset = point - end
            return (along.x * offset.y - along.y * offset.x) / (along.x * along.x + along.y * along.y).squareRoot()
        }

        let drawn = try drawnPosition(of: "+", in: edgeSVG(graph))

        #expect(drawn != placed)
        #expect(abs(distanceFromLine(drawn) - distanceFromLine(placed)) < 1e-9)
    }

    /// The edge leaves the head almost flat, then turns down towards the tail:
    /// carried straight on, the label would end up beside nothing.
    @Test func aLabelOnACurvedEdgeFollowsTheCurve() throws {
        let curved = [VPoint(x: 140, y: 190), VPoint(x: 140, y: 150), VPoint(x: 130, y: 121), VPoint(x: 100, y: 115)]
        let placed = VPoint(x: 109.03, y: 110.68)
        let graph = try laidOut(
            headLabel: LabelData(text: "+", position: placed), tailBox: VRect(x: 110, y: 190, width: 60, height: 30),
            spline: curved)

        let drawn = try drawnPosition(of: "+", in: edgeSVG(graph))

        #expect(!signGlyphs(at: drawn).intersects(headBox))
        let fromCurve = curve(curved).map { ($0 - drawn).length }.min() ?? .infinity
        #expect(fromCurve <= (placed - curved[3]).length)
    }

    @Test func aLabelOverAnotherNodeMovesClearOfItToo() throws {
        let aside = VRect(x: 115, y: 135, width: 30, height: 25)
        let graph = try laidOut(headLabel: LabelData(text: "+", position: VPoint(x: 130, y: 150)), aside: aside)

        let drawn = try drawnPosition(of: "+", in: edgeSVG(graph))

        #expect(![headBox, tailBox, aside].contains { signGlyphs(at: drawn).intersects($0) })
    }

    /// Two nodes four points apart: no place on the edge clears the head, and
    /// sliding all the way out of it would put the sign on the tail.
    @Test func aLabelThatCannotClearItsNodeStopsShortOfTheOtherEnd() throws {
        let tail = VRect(x: 50, y: 119, width: 100, height: 30)
        let short = [VPoint(x: 100, y: 119), VPoint(x: 100, y: 117.67), VPoint(x: 100, y: 116.33), VPoint(x: 100, y: 115)]
        let graph = try laidOut(
            headLabel: LabelData(text: "+", position: VPoint(x: 110, y: 110)), tailBox: tail, spline: short)

        let drawn = try drawnPosition(of: "+", in: edgeSVG(graph))

        #expect(!signGlyphs(at: drawn).intersects(tail))
    }

    @Test func noPolaritySignInTheLateProjectCLDIsUnderANode() throws {
        let example = try #require(exampleGraphs.first { $0.name == "CLD — Why Does the Project Keep Slipping?" })
        let graph = try VGraphTestApp().layoutGraph(example.vgl)
        let svg = try VSVGRenderer(logger: TestLogger()).render(graph: graph)
        let nodes: [VRect] = graph.nodes.compactMap { node in
            guard let center = try? graph.get(node: node, attribute: Attributes.Node.layoutedPos),
                let size = try? graph.get(node: node, attribute: Attributes.Node.layoutedSize)
            else { return nil }
            return VRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
        }

        let signs = drawnPositions(of: "+", in: svg) + drawnPositions(of: "\u{2212}", in: svg)

        #expect(nodes.count == graph.nodes.count)
        #expect(signs.count == graph.edges.count)
        let hidden = signs.filter { sign in nodes.contains { signGlyphs(at: sign).intersects($0) } }
        #expect(hidden.isEmpty, "signs under a node at \(hidden)")
    }
}
