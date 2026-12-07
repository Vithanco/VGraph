import App
import TestSupport
import Testing
import VGraph

@Suite("Arrows meet a node's visible outline")
struct ArrowsMeetTypeChipTests {

    @Test("Given a CRT edge, which draws an arrow only at its head, when laid out, then it carries no arrow at its tail")
    func anEdgeCarriesOnlyTheArrowsItDraws() throws {
        let graph = try VGraphTestApp().layoutGraph(
            """
            vgraph g: CRT "T" {
                node cause: Given "A cause";
                node effect: UndesirableEffect "An effect";
                edge cause -> effect;
            }
            """)

        let edge = try #require(graph.edges.first)
        let layout = try graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData)
        #expect(layout.arrowHead != nil)
        #expect(layout.arrowTail == nil)
    }

    @Test("Given a top-down CRT whose effect is wider than its short type chip, when laid out, then the arrow into it reaches its body rather than stopping level with the chip's top")
    func theArrowReachesTheBodyBesideTheChip() throws {
        let graph = try VGraphTestApp().layoutGraph(
            """
            vgraph g: CRT "T" {
                rankdir: TB;
                node cause: Given "A cause";
                node effect: UndesirableEffect "An effect described in enough words to make its node far wider than its chip";
                edge cause -> effect;
            }
            """)

        let edge = try #require(graph.edges.first)
        let layout = try graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData)
        guard case .polygon(let points) = try #require(layout.arrowHead).shape else {
            Issue.record("the arrowhead is not a polygon")
            return
        }
        let effect = Node(rawValue: "effect")
        let centre = try graph.get(node: effect, attribute: Attributes.Node.layoutedPos)
        let size = try graph.get(node: effect, attribute: Attributes.Node.layoutedSize)
        let bodyTop = centre.y - size.height / 2 + 11
        #expect(abs(points[0].y - bodyTop) < 0.01)
    }
}
