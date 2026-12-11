import VGLanguage
import VGraph

@testable import App

/// Draws every edge along `corners`, so a test decides what the layout made of it.
struct FixedRouteLayout: ForLayoutAGraph {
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

struct BlankRenderer: ForRenderAGraph {
    func recognize(_ text: String) -> Recognition { .notRendered }
    func draw(graph: VGraph, darkMode: Bool, interactive: Bool) throws(VError) -> String { "" }
    func serialize(_ drawing: String, sourceVGL: String?) -> String { drawing }
}

struct FixedRoutePorts: AppPorts {
    let logger = NoOpLogger()
    let parser = VGraphParser(logger: NoOpLogger())
    let highlighter = NullHighlighter()
    let renderer = BlankRenderer()
    let layoutEngine: FixedRouteLayout
    let documentExporter = VGLExporter()
    let fragments = VGLFragments(logger: NoOpLogger())
}

/// The report of rendering `source` with every edge drawn straight down unless
/// `route` says otherwise.
func renderedReport(
    _ source: String, view: String? = nil, route: [(Double, Double)] = [(0, 0), (0, 100)]
) throws -> QualityReport {
    let app = VGraphApplication(ports: FixedRoutePorts(layoutEngine: FixedRouteLayout(corners: route)))
    return try app.renderGraph(source, view: view).qualityReport
}
