import TestSupport
import Testing
import VGraph

@testable import VGraphvizLib

struct LayoutFromTheCentreTests {

    private func tree(_ direction: String, notation: String = "IBIS", settings: String = "", more: String = "") -> String {
        """
        vgraph t: \(notation) "T" {
            layoutDirection: \(direction);
            \(settings)
            node root: Question "What is in the middle?";
            node a: Answer "First"; node b: Answer "Second"; node c: Answer "Third"; node d: Answer "Fourth";
            node a1: Pro "Of the first"; node b1: Pro "Of the second"; node c1: Pro "Of the third"; node d1: Pro "Of the fourth";
            edge root -> a; edge root -> b; edge root -> c; edge root -> d;
            edge a -> a1; edge b -> b1; edge c -> c1; edge d -> d1;
            \(more)
        }
        """
    }

    private func position(_ id: String, in graph: VGraph) throws -> VPoint {
        try graph.get(node: Node(rawValue: id), attribute: Attributes.Node.layoutedPos)
    }

    private func sides(of source: String) throws -> (left: Set<String>, right: Set<String>) {
        let graph = try VGraphTestApp().layoutGraph(source)
        let middle = try position("root", in: graph).x
        let others = try graph.nodes.filter { $0.id != "root" }.map { ($0.id, try position($0.id, in: graph).x) }
        return (Set(others.filter { $0.1 < middle }.map { $0.0 }), Set(others.filter { $0.1 > middle }.map { $0.0 }))
    }

    @Test func theFirstHalfOfTheBranchesGoesRightAndTheRestLeft() throws {
        let sides = try sides(of: tree("bothSides"))
        #expect(sides.right == ["a", "a1", "b", "b1"])
        #expect(sides.left == ["c", "c1", "d", "d1"])
    }

    @Test func theRightHalfIsTheLargerWhenTheyCannotBeEqual() throws {
        let sides = try sides(of: tree("bothSides", more: "node e: Answer \"Fifth\"; edge root -> e;"))
        #expect(sides.right == ["a", "a1", "b", "b1", "c", "c1"])
        #expect(sides.left == ["d", "d1", "e"])
    }

    @Test func eachSideKeepsTheOrderOfTheDocument() throws {
        let graph = try VGraphTestApp().layoutGraph(tree("bothSides"))
        let down = try ["a", "b", "c", "d"].map { abs(try position($0, in: graph).y) }
        #expect(down[0] < down[1])
        #expect(down[2] < down[3])
    }

    @Test func aLongBranchIsBalancedByTheShortOnes() throws {
        let sides = try sides(
            of: tree(
                "bothSides",
                more: (2...6).map { "node a\($0): Pro \"More of the first \($0)\"; edge a -> a\($0);" }.joined(separator: "\n")))
        #expect(sides.right.contains("a"))
        #expect(sides.left == ["b", "b1", "c", "c1", "d", "d1"])
    }

    @Test func aBranchStaysOnItsSideWhateverItsDepth() throws {
        let sides = try sides(of: tree("bothSides", more: "node q: Question \"Deeper?\"; edge d1 -> q;"))
        #expect(sides.left.isSuperset(of: ["d", "d1", "q"]))
    }

    /// The left half is given to Graphviz turned round; the drawing must not show that.
    @Test func arrowsStillPointAwayFromTheCentre() throws {
        let graph = try VGraphTestApp().layoutGraph(tree("bothSides"))
        for edge in graph.edges {
            let layout = try graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData)
            let start = try #require(layout.splinePoints.first)
            let end = try #require(layout.splinePoints.last)
            let from = try position(edge.from.id, in: graph).x
            let to = try position(edge.to.id, in: graph).x
            #expect((end.x > start.x) == (to > from), "\(edge.from.id) -> \(edge.to.id)")
            #expect(layout.arrowHead != nil)
            #expect(layout.arrowTail == nil)
        }
    }

    @Test func whatNothingMayLeadIntoIsTheRootHoweverSmallItsTree() throws {
        let sides = try sides(
            of: """
                vgraph t: ImpactMapping "T" {
                    layoutDirection: bothSides;
                    node root: Goal "More guests"; node a: Actor "Guests"; node b: Actor "Cooks";
                    node loose: Actor "Suppliers"; node i: Impact "Deliver daily"; node j: Impact "Deliver less"; node k: Impact "Deliver late";
                    edge root -> a; edge root -> b; edge loose -> i; edge loose -> j; edge loose -> k;
                }
                """)
        #expect(sides.right.contains("a"))
        #expect(sides.left.contains("b"))
    }

    @Test func aDiagramWithoutARootIsLaidOutToTheRight() throws {
        let loop = """
            vgraph t: IBIS "T" {
                layoutDirection: bothSides;
                node a: Question "A?"; node b: Question "B?";
                edge a -> b; edge b -> a;
            }
            """
        #expect(try VGraphTestApp().layoutGraph(loop).edgesGivenReversed.isEmpty)
    }

    @Test func radialPutsNodesAllAroundTheRoot() throws {
        let graph = try VGraphTestApp().layoutGraph(tree("radial"))
        let middle = try position("root", in: graph)
        let others = try graph.nodes.filter { $0.id != "root" }.map { try position($0.id, in: graph) }
        #expect(others.contains { $0.x < middle.x } && others.contains { $0.x > middle.x })
        #expect(others.contains { $0.y < middle.y } && others.contains { $0.y > middle.y })
    }

    @Test func radialPicksTheEngineUnlessTheAuthorDid() throws {
        let app = VGraphTestApp()
        #expect(try app.parseGraph(tree("radial")).layoutEngineName == "neato")
        #expect(try app.parseGraph(tree("radial", settings: "layoutEngine: \"twopi\";")).layoutEngineName == "twopi")
        #expect(try app.parseGraph(tree("bothSides")).layoutEngineName == "dot")
    }

    @Test func radialLinesAreCurvedUnlessTheAuthorSaidOtherwise() throws {
        let app = VGraphTestApp()
        #expect(try DotExporter().export(graph: app.parseGraph(tree("radial"))).contains("splines=\"curved\""))
        let straight = try DotExporter().export(graph: app.parseGraph(tree("radial", settings: "splines: \"line\";")))
        #expect(straight.contains("splines=\"line\""))
        #expect(!straight.contains("curved"))
    }
}
