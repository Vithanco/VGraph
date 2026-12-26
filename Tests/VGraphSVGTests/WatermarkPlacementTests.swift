import Foundation
import TestSupport
import Testing

@testable import VGLanguage
@testable import VGraph
@testable import VGraphSVG

struct WatermarkPlacementTests {

    let bounds = VRect(x: 0, y: 0, width: 400, height: 300)
    let nodeSize = VSize(width: 120, height: 80)

    func laidOut(nodesAt centers: [VPoint], size: VSize? = nil) throws -> VGraph {
        let declarations = centers.indices.map { "    node n\($0): Question \"Node \($0)\";" }
        let source = "vgraph g: IBIS {\n" + declarations.joined(separator: "\n") + "\n}"
        var graph = try VGraphParser(logger: TestLogger()).parse(source: source)
        for (node, center) in zip(graph.nodes, centers) {
            graph = try graph.setting(node: node, attribute: Attributes.Node.layoutedPos(center))
            graph = try graph.setting(node: node, attribute: Attributes.Node.layoutedSize(size ?? nodeSize))
        }
        return try graph.setting(
            group: Group.root, attribute: Attributes.Group.layoutedBounds(bounds))
    }

    func nodeRect(at center: VPoint) -> VRect {
        VRect(
            x: center.x - nodeSize.width / 2, y: center.y - nodeSize.height / 2,
            width: nodeSize.width, height: nodeSize.height)
    }

    func svg(_ graph: VGraph, overlays: [String: NotationOverlayEntry] = [:]) throws -> String {
        try VSVGGraph.render(graph: graph, darkMode: false, logger: TestLogger(), overlayProviders: overlays).render()
    }

    /// Stands in for CLD's loop markers: drawn by the renderer, not a node or a label.
    struct MarkerOverlay: NotationOverlayProvider {
        let notationName: String
        let marker: VRect
        func boundsContributions(graph: VGraph) -> [VRect] { [marker] }
    }

    func watermarkRect(in svg: String) throws -> VRect {
        let tag = try #require(firstMatch("<use href=\"#vithanco-watermark\"([^>]*)>", in: svg))
        return VRect(
            x: try #require(number("x", in: tag)), y: try #require(number("y", in: tag)),
            width: try #require(number("width", in: tag)), height: try #require(number("height", in: tag)))
    }

    func firstMatch(_ pattern: String, in text: String) -> String? {
        let regex = try! NSRegularExpression(pattern: pattern)
        guard let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return String(text[Range(match.range(at: 1), in: text)!])
    }

    func number(_ name: String, in attributes: String) -> Double? {
        firstMatch("\\s\(name)=\"([-0-9.e]+)\"", in: attributes).flatMap { Double($0) }
    }

    func contains(_ outer: VRect, _ inner: VRect) -> Bool {
        inner.minX >= outer.minX && inner.maxX <= outer.maxX && inner.minY >= outer.minY && inner.maxY <= outer.maxY
    }

    var cornerCenters: [VPoint] {
        [
            VPoint(x: 60, y: 40), VPoint(x: 340, y: 40),
            VPoint(x: 60, y: 260), VPoint(x: 340, y: 260),
        ]
    }

    @Test func aNodeInEveryCornerDoesNotPushTheWatermarkOntoOne() throws {
        let rendered = try svg(laidOut(nodesAt: cornerCenters))
        let watermark = try watermarkRect(in: rendered)

        for center in cornerCenters {
            #expect(!watermark.intersects(nodeRect(at: center)), "watermark \(watermark) covers node at \(center)")
        }
    }

    @Test func aNodeFillingTheDiagramDoesNotSitUnderTheWatermark() throws {
        let rendered = try svg(
            laidOut(nodesAt: [VPoint(x: 200, y: 150)], size: VSize(width: 400, height: 300)))

        #expect(!(try watermarkRect(in: rendered)).intersects(bounds))
    }

    @Test func aWatermarkMovedOffTheDiagramStaysInsideTheImage() throws {
        let rendered = try svg(laidOut(nodesAt: cornerCenters))

        #expect(contains(try viewBox(of: rendered), try watermarkRect(in: rendered)))
    }

    @Test func anOverlayMarkerInTheFirstCornerIsNotCovered() throws {
        let graph = try laidOut(nodesAt: [cornerCenters[3]])
        let marker = VRect(x: 0, y: 260, width: 40, height: 40)
        let overlay = MarkerOverlay(notationName: graph.notationName, marker: marker)
        let rendered = try svg(graph, overlays: [graph.notationName: overlay.overlayEntry])

        #expect(!(try watermarkRect(in: rendered)).intersects(marker))
    }

    func laidOut(edge layout: EdgeLayoutData, label: [String] = [], dir: Attributes.Edge.Direction = .both) throws -> VGraph {
        var graph = try VGraphParser(logger: TestLogger()).parse(
            source: """
                vgraph g: IBIS {
                    node q: Question "Why?";
                    node a: Answer "Because";
                    edge q -> a;
                }
                """)
        for edge in graph.edges {
            graph = try graph.setting(edge: edge, attribute: Attributes.Edge.layoutData(layout))
            graph = try graph.setting(edge: edge, attribute: Attributes.Edge.wrappedText(label))
            graph = try graph.setting(edge: edge, attribute: Attributes.Edge.dir(dir))
        }
        return try graph.setting(group: Group.root, attribute: Attributes.Group.layoutedBounds(bounds))
    }

    @Test func aLineThroughTheFirstCornerIsNotCovered() throws {
        let line = [VPoint(x: 0, y: 200), VPoint(x: 15, y: 250), VPoint(x: 50, y: 285), VPoint(x: 100, y: 300)]
        let onTheLine = VPoint(x: 36.875, y: 263.125)

        let watermark = try watermarkRect(in: svg(laidOut(edge: EdgeLayoutData(splinePoints: line))))
        #expect(!watermark.intersects(VRect(center: onTheLine, size: VSize(width: 1, height: 1))), "watermark \(watermark)")
        #expect(contains(bounds, watermark), "another corner was free")
    }

    /// Each puts one thing at (30, 275), in the first corner, beside a line that runs elsewhere.
    static let besideTheLine: [(name: String, layout: EdgeLayoutData, label: [String])] = {
        let line = [VPoint(x: 100, y: 150), VPoint(x: 150, y: 150), VPoint(x: 250, y: 150), VPoint(x: 300, y: 150)]
        let text = LabelData(text: "mid", position: VPoint(x: 30, y: 275))
        let head = ArrowHeadData(
            shape: .polygon(points: [VPoint(x: 20, y: 265), VPoint(x: 40, y: 265), VPoint(x: 30, y: 285)]), color: "#000000")
        return [
            ("label", EdgeLayoutData(splinePoints: line, label: text), ["mid"]),
            ("head label", EdgeLayoutData(splinePoints: line, headLabel: text), []),
            ("tail label", EdgeLayoutData(splinePoints: line, tailLabel: text), []),
            ("arrowhead", EdgeLayoutData(splinePoints: line, arrowHead: head), []),
            ("arrow tail", EdgeLayoutData(splinePoints: line, arrowTail: head), []),
        ]
    }()

    @Test(arguments: besideTheLine.indices)
    func whatIsDrawnWithALineIsNotCovered(index: Int) throws {
        let (name, layout, label) = Self.besideTheLine[index]
        let drawn = VRect(center: VPoint(x: 30, y: 273), size: VSize(width: 2, height: 2))

        let watermark = try watermarkRect(in: svg(laidOut(edge: layout, label: label)))
        #expect(!watermark.intersects(drawn), "watermark \(watermark) covers the \(name)")
        #expect(contains(bounds, watermark), "another corner was free")
    }

    @Test func anArrowheadThatIsNotDrawnLeavesTheCornerFree() throws {
        let arrowhead = Self.besideTheLine[3].layout
        let watermark = try watermarkRect(in: svg(laidOut(edge: arrowhead, dir: .none)))

        #expect(watermark.x == 4.5 && watermark.maxY == 295.5, "watermark \(watermark)")
    }

    @Test func theWatermarkDoesNotSitAcrossAGroupsBorder() throws {
        var graph = try VGraphParser(logger: TestLogger()).parse(
            source: """
                vgraph g: IBIS {
                    group phase "Phase" { node q: Question "Why?"; };
                }
                """)
        let frame = VRect(x: 30, y: 150, width: 200, height: 150)
        for node in graph.nodes {
            graph = try graph.setting(node: node, attribute: Attributes.Node.layoutedPos(VPoint(x: 140, y: 190)))
            graph = try graph.setting(node: node, attribute: Attributes.Node.layoutedSize(nodeSize))
        }
        for group in graph.groups {
            graph = try graph.setting(group: group, attribute: Attributes.Group.layoutedBounds(frame))
        }
        graph = try graph.setting(group: Group.root, attribute: Attributes.Group.layoutedBounds(bounds))

        let watermark = try watermarkRect(in: svg(graph))
        #expect(contains(frame, watermark) || !watermark.intersects(frame), "watermark \(watermark) crosses \(frame)")
    }

    @Test func aFreeCornerKeepsTheWatermarkOnTheDiagramWithoutGrowingTheImage() throws {
        let occupied = Array(cornerCenters.dropFirst(2)) + [cornerCenters[1]]
        let rendered = try svg(laidOut(nodesAt: occupied))
        let watermark = try watermarkRect(in: rendered)

        #expect(contains(bounds, watermark))
        #expect(try viewBox(of: rendered) == VRect(x: -20, y: -20, width: 440, height: 340))
    }
}
