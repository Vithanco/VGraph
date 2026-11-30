// Graphviz places an end label by angle and distance from the line's end, blind
// to the node there. Nodes are drawn over edges, so a label it puts inside one
// is lost: the late-project CLD hid three polarity signs that way.

import Foundation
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

    private func laidOut(headLabel: LabelData? = nil, tailLabel: LabelData? = nil) throws -> VGraph {
        var graph = try VGraphParser(logger: TestLogger()).parse(
            source: """
                vgraph g: CLD {
                    node tail: Stock "Tail";
                    node head: Stock "Head";
                    edge tail -> head: same;
                }
                """)
        for (name, box) in [("tail", tailBox), ("head", headBox)] {
            let node = Node(rawValue: name)
            graph = try graph.setting(
                node: node, attribute: Attributes.Node.layoutedPos(VPoint(x: box.x + box.width / 2, y: box.y + box.height / 2)))
            graph = try graph.setting(node: node, attribute: Attributes.Node.layoutedSize(box.size))
        }
        return try graph.setting(
            edge: graph.edges[0].id,
            attribute: Attributes.Edge.layoutData(
                EdgeLayoutData(splinePoints: spline, headLabel: headLabel, tailLabel: tailLabel)))
    }

    private func drawnPosition(of text: String, in svg: String) throws -> VPoint {
        let pattern = #"<text transform="translate\([-0-9.]+,[-0-9.]+\)"[^>]*>"# + NSRegularExpression.escapedPattern(for: text) + "</text>"
        let match = try #require(svg.range(of: pattern, options: .regularExpression))
        let numbers = svg[match].dropFirst(#"<text transform="translate("#.count).split(separator: ")")[0]
            .split(separator: ",").compactMap { Double($0) }
        try #require(numbers.count == 2)
        return VPoint(x: numbers[0], y: numbers[1])
    }

    /// The glyphs of a one-character label: drawn centred on x, standing on the
    /// baseline at y, and no taller than the font's cap height.
    private func glyphs(at baseline: VPoint) -> VRect {
        VRect(x: baseline.x - 4.5, y: baseline.y - 11.25, width: 9, height: 11.25)
    }

    private func overlaps(_ a: VRect, _ b: VRect) -> Bool {
        min(a.maxX, b.maxX) > max(a.minX, b.minX) && min(a.maxY, b.maxY) > max(a.minY, b.minY)
    }

    private func edgeSVG(_ graph: VGraph) -> String {
        VSVGEdge.render(graph: graph, darkMode: false, logger: TestLogger()).render()
    }

    @Test func aHeadLabelInsideItsNodeMovesClearOfIt() throws {
        let graph = try laidOut(headLabel: LabelData(text: "+", position: VPoint(x: 118, y: 113)))

        let drawn = try drawnPosition(of: "+", in: edgeSVG(graph))

        #expect(!overlaps(glyphs(at: drawn), headBox))
    }

    @Test func aTailLabelInsideItsNodeMovesClearOfIt() throws {
        let graph = try laidOut(tailLabel: LabelData(text: "+", position: VPoint(x: 182, y: 197)))

        let drawn = try drawnPosition(of: "+", in: edgeSVG(graph))

        #expect(!overlaps(glyphs(at: drawn), tailBox))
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

    @Test func aLoopMarkerKeepsOffAPolaritySignWhereItIsDrawn() throws {
        // A two-node loop whose marker, at the centroid, just fits between the
        // nodes. The sign Graphviz put deep inside `a` comes out into that gap.
        var graph = try VGraphParser(logger: TestLogger()).parse(
            source: """
                vgraph g: CLD {
                    node a: Stock "A";
                    node b: Stock "B";
                    edge a -> b: same;
                    edge b -> a: same;
                }
                """)
        for (name, x) in [("a", 150.0), ("b", 250.0)] {
            graph = try graph.setting(node: Node(rawValue: name), attribute: Attributes.Node.layoutedPos(VPoint(x: x, y: 100)))
            graph = try graph.setting(
                node: Node(rawValue: name), attribute: Attributes.Node.layoutedSize(VSize(width: 60, height: 30)))
        }
        let toB = try #require(graph.edges.first { $0.to == Node(rawValue: "b") }).id
        let toA = try #require(graph.edges.first { $0.to == Node(rawValue: "a") }).id
        graph = try graph.setting(
            edge: toB,
            attribute: Attributes.Edge.layoutData(
                EdgeLayoutData(splinePoints: [VPoint(x: 180, y: 90), VPoint(x: 220, y: 90)])))
        graph = try graph.setting(
            edge: toA,
            attribute: Attributes.Edge.layoutData(
                EdgeLayoutData(
                    splinePoints: [VPoint(x: 220, y: 110), VPoint(x: 180, y: 110)],
                    headLabel: LabelData(text: "+", position: VPoint(x: 160, y: 105)))))
        graph = try graph.setting(
            group: Group.root, attribute: Attributes.Group.layoutedBounds(VRect(x: 0, y: 0, width: 400, height: 200)))

        let svg = try VSVGRenderer(logger: TestLogger()).render(graph: graph)

        let disc = try #require(
            svg.range(of: #"<circle cx="[-0-9.]+" cy="[-0-9.]+" r="[-0-9.]+" fill="transparent""#, options: .regularExpression))
        let centre = svg[disc].split(separator: "\"").compactMap { Double($0) }
        try #require(centre.count >= 2)
        let marker = VRect(x: centre[0] - 20, y: centre[1] - 20, width: 40, height: 40)
        #expect(!overlaps(marker, glyphs(at: try drawnPosition(of: "+", in: svg))))
    }
}
