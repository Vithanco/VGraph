// Behavioral tests for `TimelineOverlayProvider`. Each test verifies one
// visible-contract of the Timeline overlay's rendering: sequence-edge suppression, axis/guide emission, dark-mode token swap,
// empty-Timeline degeneracy, and the `vnotation … extends Timeline` lookup
// chain in the registry.

import TestSupport
import Testing

@testable import VGLanguage
@testable import VGraph
@testable import VGraphSVG

struct TimelineOverlayTests {

    // MARK: - Helpers

    /// Build a Timeline graph with two TimePoints + one Event, then mock the
    /// minimal layout data the renderer needs. Skips the real Graphviz layout
    /// step — tests run pure-Swift without the WASM library.
    private func makeTimelineGraph(notation: String = "Timeline") throws -> VGraph {
        let input = """
            vgraph tl: \(notation) "Test" {
                node tp1800: TimePoint "1800" [alignGroup: "1800"]
                node tp1850: TimePoint "1850" [alignGroup: "1850"]
                node ev1: Event "Napoleon" [alignGroup: "1800"]
                edge tp1800 -> tp1850: sequence
            }
            """
        let parser = VGraphParser(logger: TestLogger())
        var graph = try parser.parse(source: input)

        // Mock node positions: TimePoints on y=50, Event on y=150.
        let positions: [String: VPoint] = [
            "tp1800": VPoint(x: 100, y: 50),
            "tp1850": VPoint(x: 300, y: 50),
            "ev1": VPoint(x: 100, y: 150),
        ]
        for node in graph.nodes {
            if let pos = positions[node.id] {
                graph = try graph.setting(node: node, attribute: Attributes.Node.layoutedPos(pos))
                graph = try graph.setting(
                    node: node, attribute: Attributes.Node.layoutedSize(VSize(width: 80, height: 30)))
                graph = try graph.setting(
                    node: node,
                    attribute: Attributes.Node.wrappedText([node.id == "tp1800" ? "1800" : node.id == "tp1850" ? "1850" : "Napoleon"]))
            }
        }

        // Mock root group bounds (covers the full diagram for guide termination).
        let root = Group.root
        graph = try graph.setting(
            group: root,
            attribute: Attributes.Group.layoutedBounds(VRect(x: 0, y: 0, width: 400, height: 200)))

        return graph
    }

    // MARK: - Sequence-edge suppression

    @Test func sequenceEdgesAreNotRendered() throws {
        let graph = try makeTimelineGraph()
        let seqEdge = try #require(graph.edges.first)
        // Layout data makes the standard pipeline draw the edge unless the overlay filters it.
        let layout = EdgeLayoutData(
            splinePoints: [VPoint(x: 100, y: 50), VPoint(x: 300, y: 50)],
            color: "#000000", penwidth: 1.0
        )
        let graphWithEdge = try graph.setting(
            edge: seqEdge.id, attribute: Attributes.Edge.layoutData(layout))
        let svg = try VSVGRenderer(logger: TestLogger()).render(graph: graphWithEdge)

        #expect(!svg.contains("id=\"\(SVGElementId.edge(seqEdge.id.id))\""))
    }

    // MARK: - Axis chrome

    @Test func axisLayerEmitsBaselineDotsAndYearLabels() throws {
        let graph = try makeTimelineGraph()
        let renderer = VSVGRenderer(logger: TestLogger())
        let svg = try renderer.render(graph: graph)

        // Anchor dots (r=3).
        #expect(svg.contains("r=\"3\""), "Should emit r=3 anchor dots on the axis")
        // Year labels embedded as text content.
        #expect(svg.contains(">1800<"), "1800 year label should appear in SVG")
        #expect(svg.contains(">1850<"), "1850 year label should appear in SVG")
        // Axis baseline color (light-mode timeline.axis).
        #expect(svg.contains("#5a564e"), "Light-mode axis color should appear")
    }

    @Test(arguments: ["二〇二四年第一四半期の売上高報告と決算発表", "Mid-nineteenth-century-industrialisation"])
    func aLabelThatWrapsGainsNoSpaces(label: String) throws {
        let source = "vgraph t: Timeline \"T\" { node a: TimePoint \"\(label)\"; node b: TimePoint \"2025\"; edge a -> b; }"
        let svg = try VGraphTestApp().renderGraph(source).rendered
        #expect(svg.contains(">\(label)</text>"))
    }

    @Test func columnGuidesEmitDashedVerticals() throws {
        let graph = try makeTimelineGraph()
        let renderer = VSVGRenderer(logger: TestLogger())
        let svg = try renderer.render(graph: graph)

        // Two TimePoints → two dashed guides.
        let dashOccurrences = svg.components(separatedBy: "stroke-dasharray=\"2,4\"").count - 1
        #expect(dashOccurrences >= 2, "Each TimePoint should have its own dashed guide")
    }

    // MARK: - Dark mode token swap

    @Test func darkModeSwapsAxisAndYearTokens() throws {
        let graph = try makeTimelineGraph()
        let renderer = VSVGRenderer(logger: TestLogger())
        let dark = try renderer.render(graph: graph, darkMode: true)

        // Dark variants of timeline.axis/guide (#a8a49a) and timeline.year (#ecebe5).
        #expect(dark.contains("#a8a49a"), "Dark-mode axis/guide color should appear")
        #expect(dark.contains("#ecebe5"), "Dark-mode year-label color should appear")
        #expect(!dark.contains("#18160f"), "Light-mode year color should NOT appear in dark mode")
    }

    // MARK: - Empty Timeline (no TimePoints)

    @Test func emptyTimelineEmitsNoAxisOrGuides() throws {
        let input = """
            vgraph events: Timeline "Events Only" {
                node ev1: Event "Something happened"
            }
            """
        let parser = VGraphParser(logger: TestLogger())
        var graph = try parser.parse(source: input)
        for node in graph.nodes {
            graph = try graph.setting(
                node: node, attribute: Attributes.Node.layoutedPos(VPoint(x: 100, y: 100)))
            graph = try graph.setting(
                node: node, attribute: Attributes.Node.layoutedSize(VSize(width: 80, height: 30)))
            graph = try graph.setting(
                node: node, attribute: Attributes.Node.wrappedText(["Something happened"]))
        }
        let root = Group.root
        graph = try graph.setting(
            group: root,
            attribute: Attributes.Group.layoutedBounds(VRect(x: 0, y: 0, width: 200, height: 200)))

        let renderer = VSVGRenderer(logger: TestLogger())
        let svg = try renderer.render(graph: graph)

        // No TimePoints → no axis baseline, no guides. The Event still renders.
        #expect(!svg.contains("stroke-dasharray=\"2,4\""), "No guides without TimePoints")
        #expect(svg.contains("Something happened"), "Event still renders")
    }

    // MARK: - vnotation extension lookup chain

    @Test func vnotationExtendsTimelineResolvesToOverlay() throws {
        // The registry resolve helper directly — proves that a graph carrying
        // extensions containing "Timeline" routes to the
        // Timeline overlay, even if the notation name itself is something else.
        let parser = VGraphParser(logger: TestLogger())
        let baseInput = """
            vgraph base: Timeline "Base" {
                node tp1: TimePoint "1900" [alignGroup: "1900"]
            }
            """
        var graph = try parser.parse(source: baseInput)
        graph = graph.using(notation: "MyCustomTimeline").using(extensions: ["Timeline"])

        let providers: [String: NotationOverlayEntry] = [
            "Timeline": TimelineOverlayProvider().overlayEntry
        ]
        let resolved = NotationOverlayRegistry.resolve(graph: graph, in: providers)
        #expect(resolved != nil, "Should resolve via extensions chain")
        #expect(resolved?.notationName == "Timeline", "Should resolve to Timeline overlay")
    }

    @Test func registryReturnsNilForUnregisteredNotation() throws {
        let input = """
            vgraph ibis1: IBIS "no overlay" {
                node q: Question "?"
            }
            """
        let parser = VGraphParser(logger: TestLogger())
        let graph = try parser.parse(source: input)
        let providers: [String: NotationOverlayEntry] = [
            "Timeline": TimelineOverlayProvider().overlayEntry
        ]
        let resolved = NotationOverlayRegistry.resolve(graph: graph, in: providers)
        #expect(resolved == nil, "IBIS should not match the Timeline-only registry")
    }
}
