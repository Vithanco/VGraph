import VGLanguage
import VGraph
import VGraphMarkdown

@testable import App

/// Draws every edge along `corners`, so a test decides what the layout made of it.
/// Edges named in `unrouted` (as `"from->to"`) get no route. Nodes stand well
/// apart, except those `placing` puts at the given centres.
struct FixedRouteLayout: ForLayoutAGraph {
    let corners: [(Double, Double)]
    var unrouted: Set<String> = []
    var placing: [String: (Double, Double)] = [:]

    func layout(graph: VGraph) throws(VError) -> VGraph {
        let points = corners.map { VPoint(x: $0.0, y: $0.1) }
        var spline = [points[0]]
        for (from, to) in zip(points, points.dropFirst()) {
            spline += [from, to, to]
        }
        var result = graph
        for (index, node) in graph.nodes.enumerated() {
            let centre = placing[node.id] ?? (Double(index) * 1000, 0)
            result = try result.setting(node: node, attribute: Attributes.Node.layoutedPos(VPoint(x: centre.0, y: centre.1)))
        }
        for edge in graph.edges where !unrouted.contains("\(edge.from.description)->\(edge.to.description)") {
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
    let reportWriter = MarkdownReportWriter()
    let images = NullImages()
}

/// The report of rendering `source` with every edge drawn straight down unless
/// `route` or `unrouted` says otherwise.
func renderedReport(
    _ source: String, view: String? = nil, route: [(Double, Double)] = [(0, 0), (0, 100)],
    unrouted: Set<String> = [], placing: [String: (Double, Double)] = [:]
) throws -> QualityReport {
    let layout = FixedRouteLayout(corners: route, unrouted: unrouted, placing: placing)
    let app = VGraphApplication(ports: FixedRoutePorts(layoutEngine: layout))
    return try app.renderGraph(source, view: view).qualityReport
}
