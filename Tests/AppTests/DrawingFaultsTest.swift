import Testing
import VGraph

private func source(_ attributes: String = "") -> String {
    """
    vgraph demo: IBIS "Demo" {
      \(attributes)
      node q: Question "Which way?";
      node a: Answer "Turn left";
      edge q -> a;
    }
    """
}

struct DrawingFaultsTest {
    @Test func anEdgeTheLayoutCouldNotRouteIsReported() throws {
        let report = try renderedReport(source(), unrouted: ["q->a"])
        #expect(
            report.drawing.map { $0.message } == [
                #"Edge from "Which way?" to "Turn left" could not be routed: it is drawn as a plain straight line, without arrowhead or label"#
            ])
        #expect(report.drawing.map { $0.severity } == [.error])
        #expect(report.drawing.map { $0.target } == [.edge(from: "q", to: "a")])
    }

    @Test func aDiagramDrawnWithoutLinesHasNoUnroutedEdges() throws {
        #expect(try renderedReport(source("splines: none;"), unrouted: ["q->a"]).drawing.isEmpty)
    }

    @Test func nodesDrawnOnTopOfEachOtherAreReported() throws {
        let report = try renderedReport(source(), placing: ["q": (100, 100), "a": (110, 105)])
        #expect(report.drawing.map { $0.message } == [#"Nodes "Which way?" and "Turn left" overlap in the drawing"#])
        #expect(report.drawing.map { $0.severity } == [.warning])
        #expect(report.drawing.map { $0.target } == [.node("q")])
    }

    @Test func nodesDrawnApartAreNot() throws {
        #expect(try renderedReport(source(), placing: ["q": (100, 100), "a": (100, 300)]).drawing.isEmpty)
    }
}
