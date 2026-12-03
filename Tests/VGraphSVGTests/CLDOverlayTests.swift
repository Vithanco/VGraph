// Regression + bugfix tests for `CLDOverlayProvider`. Verifies that the
// CLD loop markers continue to render at expected positions after the
// migration from inline-in-SVGRenderer to overlay provider, AND that the
// pre-migration hardcoded `#808078` dark-mode bug is fixed (marker color
// now resolves through `SemanticColor.loopMarker`).

import TestSupport
import Testing

@testable import VGraph
@testable import VGraphSVG

struct CLDOverlayTests {

    typealias CLD = Notations.CausalLoopDiagram

    /// Build a small CLD with a 2-node reinforcing cycle, programmatically
    /// (not via VGL parser) so loop styling is wired up correctly.
    /// Includes the layout data the renderer + overlay need.
    private func makeCLDWithCycle() throws -> VGraph {
        var graph = VGraph()
        graph = try CLD.addNotation(to: graph)
        graph = graph.using(notation: "CLD")

        // Two stocks, cycle via `same` edges (which carry reinforcing loopStyle).
        let a = Node(rawValue: "a")
        let b = Node(rawValue: "b")
        graph = try graph.adding(node: a, type: CLD.NodeTypes.stock)
        graph = try graph.adding(node: b, type: CLD.NodeTypes.stock)
        graph = try graph.setting(node: a, attribute: Attributes.Node.label("A"))
        graph = try graph.setting(node: b, attribute: Attributes.Node.label("B"))
        graph = try graph.setting(node: a, attribute: Attributes.Node.wrappedText(["A"]))
        graph = try graph.setting(node: b, attribute: Attributes.Node.wrappedText(["B"]))

        let e1 = Edge(string: "e1", from: "a", to: "b")
        let e2 = Edge(string: "e2", from: "b", to: "a")
        graph = try graph.adding(edge: e1, edgeType: CLD.EdgeTypes.same)
        graph = try graph.adding(edge: e2, edgeType: CLD.EdgeTypes.same)

        // Mock layout positions. Centroid will be (200, 100).
        graph = try graph.setting(
            node: a, attribute: Attributes.Node.layoutedPos(VPoint(x: 100, y: 100)))
        graph = try graph.setting(
            node: b, attribute: Attributes.Node.layoutedPos(VPoint(x: 300, y: 100)))
        graph = try graph.setting(
            node: a, attribute: Attributes.Node.layoutedSize(VSize(width: 60, height: 30)))
        graph = try graph.setting(
            node: b, attribute: Attributes.Node.layoutedSize(VSize(width: 60, height: 30)))

        // Mock edge layout: spline endpoints offset so loopDirection's Shoelace
        // algorithm forms a quadrilateral with real area.
        let topLayout = EdgeLayoutData(
            splinePoints: [VPoint(x: 130, y: 90), VPoint(x: 270, y: 90)],
            color: "#000000", penwidth: 1.0
        )
        let bottomLayout = EdgeLayoutData(
            splinePoints: [VPoint(x: 270, y: 110), VPoint(x: 130, y: 110)],
            color: "#000000", penwidth: 1.0
        )
        graph = try graph.setting(edge: e1.id, attribute: Attributes.Edge.layoutData(topLayout))
        graph = try graph.setting(edge: e2.id, attribute: Attributes.Edge.layoutData(bottomLayout))

        // Root group bounds.
        let root = Group.root
        graph = try graph.setting(
            group: root,
            attribute: Attributes.Group.layoutedBounds(
                VRect(x: 0, y: 0, width: 400, height: 200)))

        return graph
    }

    // MARK: - Regression: loop markers still render

    @Test func loopMarkerRendersWithExpectedMarkup() throws {
        let graph = try makeCLDWithCycle()
        let renderer = VSVGRenderer(logger: TestLogger())
        let svg = try renderer.render(graph: graph)

        #expect(svg.contains(##"class="loop-indicator""##), "Should emit loop-indicator <g> group")
        #expect(svg.contains(">R<"), "Reinforcing cycle should produce an 'R' letter")
        #expect(svg.contains(" A "), "Loop marker arc path command should appear")
    }

    @Test func loopMarkerAppearsNearCentroid() throws {
        // 2-node cycle with nodes at x=100, x=300 → centroid x=200.
        // SVG output uses `200.0` (Swift's default Double formatting), so
        // accept either `200.0` or `200` to be format-agnostic.
        let graph = try makeCLDWithCycle()
        let renderer = VSVGRenderer(logger: TestLogger())
        let svg = try renderer.render(graph: graph)
        #expect(
            svg.contains("x=\"200.0\"") || svg.contains("x=\"200\""),
            "Marker label should be placed at centroid x=200"
        )
    }

    /// The centre of the drawn marker, read from its hit disc.
    private func markerBox(in svg: String) throws -> VRect {
        let disc = try #require(
            svg.range(of: #"<circle cx="[-0-9.]+" cy="[-0-9.]+" r="[-0-9.]+" fill="transparent""#, options: .regularExpression))
        let numbers = svg[disc].split(separator: "\"").compactMap { Double($0) }
        try #require(numbers.count >= 2)
        return VRect(x: numbers[0] - 20, y: numbers[1] - 20, width: 40, height: 40)
    }

    @Test func aLoopMarkerMovesOffANodeAtItsCentroid() throws {
        var graph = try makeCLDWithCycle()
        let c = Node(rawValue: "c")
        graph = try graph.adding(node: c, type: CLD.NodeTypes.stock)
        graph = try graph.setting(node: c, attribute: Attributes.Node.wrappedText(["C"]))
        graph = try graph.setting(node: c, attribute: Attributes.Node.layoutedPos(VPoint(x: 200, y: 100)))
        graph = try graph.setting(node: c, attribute: Attributes.Node.layoutedSize(VSize(width: 60, height: 30)))

        let svg = try VSVGRenderer(logger: TestLogger()).render(graph: graph)

        #expect(!(try markerBox(in: svg)).intersects(VRect(x: 170, y: 85, width: 60, height: 30)))
    }

    @Test func aLoopMarkerMovesOffAPolaritySignAtItsCentroid() throws {
        var graph = try makeCLDWithCycle()
        let sign = LabelData(text: "+", position: VPoint(x: 200, y: 100), fontSize: 13)
        graph = try graph.setting(
            edge: Edge.Id(rawValue: "e1"),
            attribute: Attributes.Edge.layoutData(
                EdgeLayoutData(
                    splinePoints: [VPoint(x: 130, y: 90), VPoint(x: 270, y: 90)], color: "#000000", penwidth: 1.0,
                    headLabel: sign)))

        let svg = try VSVGRenderer(logger: TestLogger()).render(graph: graph)

        #expect(!(try markerBox(in: svg)).intersects(VRect(x: 193.5, y: 93.5, width: 13, height: 13)))
    }

    /// The sign Graphviz put deep inside `a` is drawn in the gap between the
    /// nodes, where the marker at the centroid would otherwise sit.
    @Test func aLoopMarkerKeepsOffAPolaritySignWhereItIsDrawn() throws {
        var graph = try makeCLDWithCycle()
        for (name, x) in [("a", 150.0), ("b", 250.0)] {
            graph = try graph.setting(node: Node(rawValue: name), attribute: Attributes.Node.layoutedPos(VPoint(x: x, y: 100)))
        }
        graph = try graph.setting(
            edge: Edge.Id(rawValue: "e1"),
            attribute: Attributes.Edge.layoutData(EdgeLayoutData(splinePoints: [VPoint(x: 180, y: 90), VPoint(x: 220, y: 90)])))
        graph = try graph.setting(
            edge: Edge.Id(rawValue: "e2"),
            attribute: Attributes.Edge.layoutData(
                EdgeLayoutData(
                    splinePoints: [VPoint(x: 220, y: 110), VPoint(x: 180, y: 110)],
                    headLabel: LabelData(text: "+", position: VPoint(x: 160, y: 105)))))

        let svg = try VSVGRenderer(logger: TestLogger()).render(graph: graph)

        #expect(!(try markerBox(in: svg)).intersects(signGlyphs(at: try drawnPosition(of: "+", in: svg))))
    }

    // MARK: - Bug fix: dark mode now applies

    @Test func lightModeUsesLightToken() throws {
        let graph = try makeCLDWithCycle()
        let renderer = VSVGRenderer(logger: TestLogger())
        let svg = try renderer.render(graph: graph, darkMode: false)
        // SemanticColor.loopMarker lightHex = #808078.
        #expect(svg.contains("#808078"), "Light-mode marker color should be #808078")
    }

    @Test func darkModeUsesDarkToken() throws {
        // BUG FIX: pre-migration code hardcoded `#808078` and ignored
        // SemanticColor.loopMarker's dark variant. After the migration the
        // dark hex (#a8a49a) should appear in the marker markup.
        let graph = try makeCLDWithCycle()
        let renderer = VSVGRenderer(logger: TestLogger())
        let svg = try renderer.render(graph: graph, darkMode: true)
        // SemanticColor.loopMarker darkHex = #a8a49a.
        #expect(svg.contains("#a8a49a"), "Dark-mode marker color should be #a8a49a")
    }

    // MARK: - Empty CLD (no cycles)

    @Test func cldWithoutCyclesEmitsNoLoopMarkers() throws {
        var graph = VGraph()
        graph = try CLD.addNotation(to: graph)
        graph = graph.using(notation: "CLD")

        let a = Node(rawValue: "a")
        let b = Node(rawValue: "b")
        graph = try graph.adding(node: a, type: CLD.NodeTypes.stock)
        graph = try graph.adding(node: b, type: CLD.NodeTypes.stock)
        graph = try graph.setting(node: a, attribute: Attributes.Node.wrappedText(["A"]))
        graph = try graph.setting(node: b, attribute: Attributes.Node.wrappedText(["B"]))

        let e1 = Edge(string: "e1", from: "a", to: "b")
        graph = try graph.adding(edge: e1, edgeType: CLD.EdgeTypes.same)

        graph = try graph.setting(
            node: a, attribute: Attributes.Node.layoutedPos(VPoint(x: 100, y: 100)))
        graph = try graph.setting(
            node: b, attribute: Attributes.Node.layoutedPos(VPoint(x: 200, y: 100)))
        graph = try graph.setting(
            node: a, attribute: Attributes.Node.layoutedSize(VSize(width: 60, height: 30)))
        graph = try graph.setting(
            node: b, attribute: Attributes.Node.layoutedSize(VSize(width: 60, height: 30)))
        let root = Group.root
        graph = try graph.setting(
            group: root,
            attribute: Attributes.Group.layoutedBounds(
                VRect(x: 0, y: 0, width: 300, height: 200)))

        let renderer = VSVGRenderer(logger: TestLogger())
        let svg = try renderer.render(graph: graph)
        // Match the drawn element, not the `.loop-indicator` rule baked into the
        // static hover <style> (which is present regardless of cycles).
        #expect(!svg.contains("class=\"loop-indicator\""), "Acyclic CLD should emit no loop markers")
    }
}
