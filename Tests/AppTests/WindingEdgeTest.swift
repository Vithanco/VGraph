import Testing
import VGraph

private let source = """
    vgraph demo: IBIS "Demo" {
      node q: Question "Which way?";
      node a: Answer "Turn left";
      edge q -> a;
    }
    """

struct WindingEdgeTest {
    @Test func aLineThatTurnsBackThreeTimesIsADrawingFinding() throws {
        let report = try renderedReport(source, route: [(0, 0), (40, 25), (0, 50), (40, 75), (0, 100)])
        #expect(
            report.drawing.map { $0.message } == [
                #"Edge from "Which way?" to "Turn left" winds: its line turns back three times"#
            ])
        #expect(report.drawing.map { $0.severity } == [.warning])
        #expect(report.drawing.map { $0.target } == [.edge(from: "q", to: "a")])
    }

    @Test func aLineThatTurnsBackTwiceIsNot() throws {
        #expect(try renderedReport(source, route: [(0, 0), (40, 33), (0, 66), (40, 100)]).drawing.isEmpty)
    }
}
