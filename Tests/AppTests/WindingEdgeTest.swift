import Testing
import VGLanguage
import VGraph

@testable import App

/// Draws every edge along `corners`, so a test decides what the layout made of it.
private struct FixedRouteLayout: ForLayoutAGraph {
    let corners: [(Double, Double)]

    func layout(graph: VGraph) throws(VError) -> VGraph {
        let points = corners.map { VPoint(x: $0.0, y: $0.1) }
        var spline = [points[0]]
        for (from, to) in zip(points, points.dropFirst()) {
            spline += [from, to, to]
        }
        var result = graph
        for edge in graph.edges {
            result = try result.setting(
                edge: edge.id, attribute: Attributes.Edge.layoutData(EdgeLayoutData(splinePoints: spline)))
        }
        return result
    }
}

private struct BlankRenderer: ForRenderAGraph {
    func recognize(_ text: String) -> Recognition { .notRendered }
    func draw(graph: VGraph, darkMode: Bool, interactive: Bool) throws(VError) -> String { "" }
    func serialize(_ drawing: String, sourceVGL: String?) -> String { drawing }
}

private struct FixedRoutePorts: AppPorts {
    let logger = NoOpLogger()
    let parser = VGraphParser(logger: NoOpLogger())
    let highlighter = NullHighlighter()
    let renderer = BlankRenderer()
    let layoutEngine: FixedRouteLayout
    let documentExporter = VGLExporter()
    let fragments = VGLFragments(logger: NoOpLogger())
}

private let source = """
    vgraph demo: IBIS "Demo" {
      node q: Question "Which way?";
      node a: Answer "Turn left";
      edge q -> a;
    }
    """

private func warnings(drawingEveryEdgeThrough corners: [(Double, Double)]) throws -> [MessageWithSeverity] {
    let app = VGraphApplication(ports: FixedRoutePorts(layoutEngine: FixedRouteLayout(corners: corners)))
    return try app.renderGraph(source).qualityReport.warnings
}

struct WindingEdgeTest {
    @Test func aLineThatTurnsBackThreeTimesIsReported() throws {
        let found = try warnings(drawingEveryEdgeThrough: [(0, 0), (40, 25), (0, 50), (40, 75), (0, 100)])
        #expect(found.map { $0.message } == [#"Edge from "Which way?" to "Turn left" winds: its line turns back three times"#])
        #expect(found.map { $0.target } == [.edge(from: "q", to: "a")])
    }

    @Test func aLineThatTurnsBackTwiceIsNot() throws {
        #expect(try warnings(drawingEveryEdgeThrough: [(0, 0), (40, 33), (0, 66), (40, 100)]).isEmpty)
    }
}
