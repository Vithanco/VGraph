import Foundation
import TestSupport
import Testing
import VGraph

@testable import VGraphSVG

/// ADR-0042.
struct BackLinkRenderTests {

    private func tree(_ edges: String = "edge c -> a", settings: String = "") -> String {
        """
        vgraph t: CRT "T" {
            \(settings)
            node x: Changeable "The cause that starts it"
            node a: IntermediateEffect "First effect"
            node b: IntermediateEffect "Second effect"
            node c: UndesirableEffect "Third effect"
            node d: UndesirableEffect "Where it leads"
            edge x -> a
            edge a -> b
            edge b -> c
            edge c -> d
            \(edges)
        }
        """
    }

    private func height(_ node: String, in graph: VGraph) throws -> Double {
        -(try graph.get(node: Node(rawValue: node), attribute: Attributes.Node.layoutedPos)).y
    }

    /// Declared effect first, where Graphviz left to itself starts from the effect.
    @Test func theBackLinkDoesNotPullItsEndDown() throws {
        let graph = try VGraphTestApp().layoutGraph(
            """
            vgraph t: CRT "T" {
                node c: UndesirableEffect "Third effect"
                node d: UndesirableEffect "Where it leads"
                node b: IntermediateEffect "Second effect"
                node a: IntermediateEffect "First effect"
                node x: Changeable "The cause that starts it"
                edge c -> a
                edge c -> d
                edge b -> c
                edge a -> b
                edge x -> a
            }
            """)
        let heights = try ["x", "a", "b", "c", "d"].map { try height($0, in: graph) }
        #expect(heights == heights.sorted())
    }

    /// The layout engine got it turned round; the drawing must not show that.
    @Test func itsArrowStillPointsAtTheCause() throws {
        let graph = try VGraphTestApp().layoutGraph(tree())
        let edge = try #require(graph.edges.first { $0.from.id == "c" && $0.to.id == "a" })
        let layout = try graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData)
        let start = try #require(layout.splinePoints.first)
        let end = try #require(layout.splinePoints.last)
        #expect(-start.y > -end.y)
        #expect(layout.arrowHead != nil)
        #expect(layout.arrowTail == nil)
    }

    @Test func aChosenBackLinkDecidesWhatIsAtTheBottom() throws {
        let source = tree().replacingOccurrences(of: "edge a -> b", with: "edge a -> b [backLink: true]")
        let graph = try VGraphTestApp().layoutGraph(source)
        #expect(try height("b", in: graph) < height("c", in: graph))
        #expect(try height("c", in: graph) < height("a", in: graph))
    }

    @Test func aNumberedMarkerSitsOnIt() throws {
        let svg = try VGraphTestApp().renderGraph(tree()).rendered
        #expect(svg.components(separatedBy: "class=\"loop-indicator\"").count == 2)
        #expect(svg.contains(">1</text>"))
        #expect(svg.contains("Loop 1 is drawn as closing here"))
    }

    @Test func onAShortLineItStaysOffTheBoxes() throws {
        let short = """
            vgraph t: CRT "T" {
                node a: IntermediateEffect "First effect"
                node b: IntermediateEffect "Second effect"
                node c: UndesirableEffect "Third effect"
                edge a -> b
                edge b -> c
                edge c -> a
            }
            """
        let graph = try VGraphTestApp().layoutGraph(short)
        let marker = try #require(BackLinkOverlayProvider("CRT").boundsContributions(graph: graph).first)
        for box in SVGRenderQueries.collectNodeRects(graph: graph) { #expect(!marker.intersects(box)) }
    }

    @Test func parallelBackLinksShareOneMarker() throws {
        let svg = try VGraphTestApp().renderGraph(tree("edge c -> a\nedge c -> a")).rendered
        #expect(svg.components(separatedBy: "#7c3aed").count > 3)
        #expect(svg.components(separatedBy: "class=\"loop-indicator\"").count == 2)
    }

    @Test func hoveringTheMarkerLightsTheLoopAndNothingElse() throws {
        let svg = try VGraphTestApp().renderGraph(tree()).rendered
        let rule = try #require(svg.components(separatedBy: "\n").first { $0.contains(":has(#back-link-") })
        for node in ["a", "b", "c"] { #expect(rule.contains("#node-\(node)"), "\(node)") }
        for node in ["x", "d"] { #expect(!rule.contains("#node-\(node)"), "\(node)") }
    }

    @Test func turnedOffThereIsNoMarker() throws {
        let svg = try VGraphTestApp().renderGraph(tree(settings: "loopMarkers: none")).rendered
        #expect(!svg.contains("class=\"loop-indicator\""))
        #expect(svg.contains("#7c3aed"))
    }

    @Test func darkModeUsesTheDarkTokens() throws {
        let svg = try VGraphTestApp().renderGraph(tree(), darkMode: true).rendered.lowercased()
        #expect(svg.contains("#a78bfa"))
        #expect(svg.contains("#7a66b3"))
        #expect(!svg.contains("#7c3aed"))
    }

    @Test func aTreeWithoutALoopLooksAsBefore() throws {
        let svg = try VGraphTestApp().renderGraph(tree("")).rendered
        #expect(!svg.contains("loop-indicator\""))
        #expect(!svg.contains("#7c3aed"))
        #expect(!svg.contains("#b590f1"))
    }
}
