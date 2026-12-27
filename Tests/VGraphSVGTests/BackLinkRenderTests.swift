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

    @Test func inACurrentRealityTreeTheTooltipSaysWhetherTheLoopKeepsItselfGoing() throws {
        let sustained = try VGraphTestApp().renderGraph(tree()).rendered
        #expect(sustained.contains("Loop 1 is drawn as closing here. It is self-sustaining: it goes on without any root cause."))

        let dependent = try VGraphTestApp().renderGraph(
            tree("node and1: AndJunctor\nedge c -> and1\nedge x -> and1\nedge and1 -> a").replacingOccurrences(
                of: "edge x -> a\n", with: "")
        ).rendered
        #expect(dependent.contains("Loop 1 is drawn as closing here. It is dependent: it stops without a root cause outside it."))
    }

    @Test func aMarkerForBothKindsSaysSo() throws {
        let svg = try VGraphTestApp().renderGraph(
            """
            vgraph t: CRT "T" {
                node x: Changeable "X"
                node a: IntermediateEffect "A"
                node b: IntermediateEffect "B"
                node d: IntermediateEffect "D"
                node c: UndesirableEffect "C"
                node both: AndJunctor
                edge a -> b
                edge b -> c
                edge a -> both
                edge x -> both
                edge both -> d
                edge d -> c
                edge c -> a [backLink: true]
            }
            """
        ).rendered
        #expect(svg.contains("Loop 1 is drawn as closing here. It stands for several loops, self-sustaining and dependent ones."))
    }

    private func notes(_ body: String) throws -> [String] {
        let svg = try VGraphTestApp().renderGraph("vgraph t: CRT \"T\" {\n\(body)\n}").rendered
        return svg.components(separatedBy: "<title>").dropFirst().compactMap { $0.components(separatedBy: "</title>").first }
            .filter { $0.contains("drawn as closing here") }.sorted()
    }

    /// The report calls this one loop, which X only feeds.
    @Test func aSecondWayRoundDoesNotMakeALoopDependent() throws {
        let sustained = "is drawn as closing here. It is self-sustaining: it goes on without any root cause."
        #expect(
            try notes(
                """
                node x: Changeable "X"; node both: AndJunctor;
                node a: IntermediateEffect "A"; node b: UndesirableEffect "B";
                edge a -> b; edge b -> a; edge b -> both; edge x -> both; edge both -> a;
                """) == ["Loop 1 \(sustained)", "Loop 2 \(sustained)"])
    }

    @Test func aSecondWayRoundThatAlsoStopsLeavesTheLoopDependent() throws {
        let found = try notes(
            """
            node x: Changeable "X"; node y: Changeable "Y"; node p: AndJunctor; node q: AndJunctor;
            node a: IntermediateEffect "A"; node b: UndesirableEffect "B";
            edge a -> b; edge b -> p; edge x -> p; edge p -> a; edge b -> q; edge y -> q; edge q -> a;
            """)
        #expect(!found.isEmpty)
        #expect(found.allSatisfy { $0.hasSuffix("It is dependent: it stops without a root cause outside it.") })
    }

    @Test func aLoopOfJunctorsIsOfNeitherKind() throws {
        #expect(
            try notes(
                """
                node x: Changeable "X"; node u: UndesirableEffect "U"; node p: AndJunctor; node q: AndJunctor;
                edge x -> u; edge x -> p; edge p -> q; edge q -> p;
                """) == ["Loop 1 is drawn as closing here"])
    }

    @Test func aFutureRealityTreeSaysNothingOfRootCauses() throws {
        let svg = try VGraphTestApp().renderGraph(
            "vgraph t: FRT \"T\" {\nnode a: IntermediateEffect \"A\"\nnode b: DesirableEffect \"B\"\nedge a -> b\nedge b -> a\n}"
        ).rendered
        #expect(svg.contains("is drawn as closing here</title>"))
    }

    @Test func turnedOffThereIsNoMarker() throws {
        let svg = try VGraphTestApp().renderGraph(tree(settings: "loopMarkers: none")).rendered
        #expect(!svg.contains("class=\"loop-indicator\""))
        #expect(svg.contains("#7c3aed"))
    }

    /// It shows which types may lead to which, so nothing in it runs in a circle.
    @Test(arguments: ["CRT", "FRT", "TRT"])
    func aMetagraphHasNoLoops(notation: String) throws {
        let svg = try VGraphTestApp().renderGraph("metagraph \(notation)").rendered
        #expect(!svg.contains("class=\"loop-indicator\""))
        #expect(!svg.contains("#7c3aed"))
        #expect(!svg.contains("#b590f1"))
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
