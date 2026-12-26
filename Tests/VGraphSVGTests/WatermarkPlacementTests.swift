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
        let names = centers.indices.map { "n\($0)" }
        return try laidOut(source, nodes: Dictionary(uniqueKeysWithValues: zip(names, centers)), size: size ?? nodeSize)
    }

    func laidOut(_ source: String, nodes: [String: VPoint], size: VSize = VSize(width: 10, height: 10)) throws -> VGraph {
        var graph = try VGraphParser(logger: TestLogger()).parse(source: source)
        for (name, center) in nodes {
            graph = try graph.setting(node: Node(rawValue: name), attribute: Attributes.Node.layoutedPos(center))
            graph = try graph.setting(node: Node(rawValue: name), attribute: Attributes.Node.layoutedSize(size))
        }
        return try graph.setting(group: Group.root, attribute: Attributes.Group.layoutedBounds(bounds))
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

    func laidOut(edge layout: EdgeLayoutData, dir: Attributes.Edge.Direction = .both) throws -> VGraph {
        var graph = try laidOut(Self.unrouted, nodes: [:])
        for edge in graph.edges {
            graph = try graph.setting(edge: edge, attribute: Attributes.Edge.layoutData(layout))
            graph = try graph.setting(edge: edge, attribute: Attributes.Edge.wrappedText(layout.label.map { [$0.text] } ?? []))
            graph = try graph.setting(edge: edge, attribute: Attributes.Edge.dir(dir))
        }
        return graph
    }

    @Test func aLineThroughTheFirstCornerIsNotCovered() throws {
        let line = [VPoint(x: 0, y: 200), VPoint(x: 15, y: 250), VPoint(x: 50, y: 285), VPoint(x: 100, y: 300)]
        let onTheLine = VPoint(x: 36.875, y: 263.125)

        let watermark = try watermarkRect(in: svg(laidOut(edge: EdgeLayoutData(splinePoints: line))))
        #expect(!watermark.intersects(VRect(center: onTheLine, size: VSize(width: 1, height: 1))), "watermark \(watermark)")
        #expect(contains(bounds, watermark), "another corner was free")
    }

    static let elsewhere = [VPoint(x: 100, y: 150), VPoint(x: 150, y: 150), VPoint(x: 250, y: 150), VPoint(x: 300, y: 150)]
    static let text = LabelData(text: "mid", position: VPoint(x: 30, y: 275))
    static let head = ArrowHeadData(
        shape: .polygon(points: [VPoint(x: 20, y: 265), VPoint(x: 40, y: 265), VPoint(x: 30, y: 285)]), color: "#000000")

    /// Each puts one thing in the first corner, beside a line that runs elsewhere.
    @Test(arguments: [
        (what: "label", layout: EdgeLayoutData(splinePoints: elsewhere, label: text)),
        (what: "head label", layout: EdgeLayoutData(splinePoints: elsewhere, headLabel: text)),
        (what: "tail label", layout: EdgeLayoutData(splinePoints: elsewhere, tailLabel: text)),
        (what: "arrowhead", layout: EdgeLayoutData(splinePoints: elsewhere, arrowHead: head)),
        (what: "arrow tail", layout: EdgeLayoutData(splinePoints: elsewhere, arrowTail: head)),
    ])
    func whatIsDrawnWithALineIsNotCovered(what: String, layout: EdgeLayoutData) throws {
        try expectFreeCorner(insteadOf: VPoint(x: 30, y: 273), in: laidOut(edge: layout))
    }

    @Test func anArrowheadThatIsNotDrawnLeavesTheCornerFree() throws {
        let arrowhead = EdgeLayoutData(splinePoints: Self.elsewhere, arrowHead: Self.head)
        let watermark = try watermarkRect(in: svg(laidOut(edge: arrowhead, dir: .none)))

        #expect(watermark.x == 4.5 && watermark.maxY == 295.5, "watermark \(watermark)")
    }

    func expectFreeCorner(insteadOf drawn: VPoint, in graph: VGraph) throws {
        let watermark = try watermarkRect(in: svg(graph, overlays: NotationOverlayRegistry.default))
        #expect(!watermark.intersects(VRect(center: drawn, size: VSize(width: 2, height: 2))), "watermark \(watermark)")
        #expect(contains(bounds, watermark), "another corner was free")
    }

    /// The badge sits on the middle control point, which the line passes at a distance.
    @Test func theBadgeOfALineIsNotCovered() throws {
        var graph = try laidOut(
            #"vgraph g: IBIS { node q: Question "Why?"; node a: Answer "Because"; edge q -> a [url: "https://vithanco.com"]; }"#, nodes: [:])
        let line = [VPoint(x: 200, y: 50), VPoint(x: 250, y: 50), VPoint(x: 30, y: 275), VPoint(x: 350, y: 50)]
        for edge in graph.edges {
            graph = try graph.setting(edge: edge, attribute: Attributes.Edge.layoutData(EdgeLayoutData(splinePoints: line)))
        }

        try expectFreeCorner(insteadOf: VPoint(x: 30, y: 275), in: graph)
    }

    @Test func theBadgeOverhangingANodeIsNotCovered() throws {
        let graph = try laidOut(
            #"vgraph g: IBIS { node q: Question "Why?" [url: "https://vithanco.com"]; }"#, nodes: ["q": VPoint(x: -1, y: 273)])

        try expectFreeCorner(insteadOf: VPoint(x: 7, y: 270), in: graph)
    }

    @Test func theBadgeInAGroupsCornerIsNotCovered() throws {
        var graph = try laidOut(
            #"vgraph g: IBIS { group phase "Phase" { url: "https://vithanco.com"; node q: Question "Why?"; }; }"#,
            nodes: ["q": VPoint(x: -100, y: 240)])
        for group in graph.groups {
            graph = try graph.setting(
                group: group, attribute: Attributes.Group.layoutedBounds(VRect(x: -200, y: 200, width: 252, height: 100)))
        }

        try expectFreeCorner(insteadOf: VPoint(x: 46, y: 293), in: graph)
    }

    static let unrouted = #"vgraph g: IBIS { node q: Question "Why?"; node a: Answer "Because"; edge q -> a; }"#

    @Test func aLineGraphvizCouldNotRouteIsNotCovered() throws {
        let graph = try laidOut(Self.unrouted, nodes: ["q": VPoint(x: -100, y: 273), "a": VPoint(x: 200, y: 273)])

        try expectFreeCorner(insteadOf: VPoint(x: 30, y: 273), in: graph)
    }

    @Test func anUnroutedLineThatPassesTheCornerLeavesItFree() throws {
        let graph = try laidOut(Self.unrouted, nodes: ["q": VPoint(x: 10, y: 230), "a": VPoint(x: 390, y: 299)])
        let watermark = try watermarkRect(in: svg(graph))

        #expect(watermark.x == 4.5 && watermark.maxY == 295.5, "watermark \(watermark)")
    }

    func timeline(_ timePoints: [VPoint], label: String = "1815") throws -> VGraph {
        let names = timePoints.indices.map { "t\($0)" }
        let source = "vgraph g: Timeline {\n" + names.map { "    node \($0): TimePoint \"\(label)\";" }.joined(separator: "\n") + "\n}"
        return try laidOut(source, nodes: Dictionary(uniqueKeysWithValues: zip(names, timePoints)))
    }

    @Test func aTimelinesGuideIsNotCovered() throws {
        try expectFreeCorner(insteadOf: VPoint(x: 30, y: 271), in: timeline([VPoint(x: 30, y: 20)]))
    }

    @Test func aTimelinesAxisIsNotCovered() throws {
        try expectFreeCorner(insteadOf: VPoint(x: 25, y: 273), in: timeline([VPoint(x: -10, y: 273), VPoint(x: 200, y: 273)]))
    }

    static let wideYear = "Mid-nineteenth-century"

    /// Far wider than its time point's box, and drawn below it.
    @Test func aTimelinesYearLabelIsNotCovered() throws {
        try expectFreeCorner(insteadOf: VPoint(x: 41, y: 267), in: timeline([VPoint(x: 80, y: 250)], label: Self.wideYear))
    }

    @Test func aYearLabelPastTheEdgeOfADiagramIsNotCutOff() throws {
        let graph = try timeline([VPoint(x: 10, y: 20)], label: Self.wideYear)
        let halfTheLabel = 60.0

        #expect(try viewBox(of: svg(graph, overlays: NotationOverlayRegistry.default)).minX < 10 - halfTheLabel)
    }

    @Test func theWatermarkDoesNotSitAcrossAGroupsBorder() throws {
        let frame = VRect(x: 30, y: 150, width: 200, height: 150)
        var graph = try laidOut(
            #"vgraph g: IBIS { group phase "Phase" { node q: Question "Why?"; }; }"#,
            nodes: ["q": VPoint(x: 140, y: 190)], size: nodeSize)
        for group in graph.groups {
            graph = try graph.setting(group: group, attribute: Attributes.Group.layoutedBounds(frame))
        }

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
