// Adapter that computes Graphviz layout in-process using the swiftGraphviz C library.

import SwiftGraphviz
import VGraph

/// Whether `engine` writes a cluster's box on every build. Native neato does,
/// but only through IPSEPCOLA, which the wasm Graphviz is built without; there
/// the box is never written, and reading it reads whatever memory is there.
private func laysOutClusters(_ engine: GVLayoutEngine) -> Bool {
    [.dot, .fdp, .osage, .patchwork].contains(engine)
}

#if !os(WASI)
    import Foundation  // DispatchQueue — not available (or needed) in embedded wasm
#endif

#if !os(WASI)
    /// Serial queue protecting the non-thread-safe Graphviz C library. Process-global
    /// (a file-level `let`, not a static member — generic types can't have stored
    /// statics) so all engine instances share one queue: the C library uses shared
    /// static state (parser, gvContext). Embedded wasm is single-threaded, so it is
    /// not compiled there.
    private let graphvizLibQueue = DispatchQueue(label: "com.vgraph.graphviz-lib")
#endif

/// In-process Graphviz layout engine using the swiftGraphviz C library.
public struct GraphvizLibLayoutEngine<Logger: ForLogMessages>: ForLayoutAGraph {

    /// Logger used to surface anomalies in the input DOT (e.g. edges without an
    /// `id` attribute, which we cannot key layout data for).
    private let logger: Logger

    public init(logger: Logger) {
        self.logger = logger
    }

    // No-argument convenience (silent logging) — used by tests.
    // (Defined below as a constrained extension so `Logger` is inferred.)

    // MARK: - ForLayoutAGraph

    /// The DOT round-trip: export the graph to DOT, let Graphviz lay it out,
    /// apply the resulting geometry back onto the graph.
    ///
    /// This is the only place that knows layout here happens *via DOT*. The
    /// port (`ForLayoutAGraph`) is stated at the graph level, so callers never
    /// see the interchange format.
    public func layout(graph: VGraph) throws(VError) -> VGraph {
        let reversed = graph.edgesGivenReversed
        let dotSource = try DotExporter(forLayout: true).export(graph: graph, reversed: reversed)
        logger.debug("[GraphvizLibLayoutEngine] === DOT Output ===")
        logger.debug(dotSource)

        let layoutData = try computeLayout(dot: dotSource, engine: graph.layoutEngineName)

        let turned = layoutData.turningRound(edges: Set(reversed.map { $0.description }))
        guard graph.isLaidOutByHand else { return try applyLayoutData(turned, to: graph, logger: logger) }
        let placed = turned.atPositions(of: graph)
        guard graph.leavesLinesToDirection else { return try applyLayoutData(placed, to: graph, logger: logger) }
        let around = try LinesAroundNodes(of: graph, reversed: reversed).lines(insteadOf: placed.edgeLayouts) { dot throws(VError) in
            try computeLayout(dot: dot, engine: graph.layoutEngineName)
        }
        return try applyLayoutData(placed.withLines(around), to: graph, logger: logger)
    }

    // MARK: - Layout computation

    /// Lay out a DOT source directly. Public because the layout-extraction
    /// tests drive it with hand-written DOT; `layout(graph:)` is the path
    /// production code takes.
    public func computeLayout(dot: String, engine: String) throws(VError) -> GraphLayoutData {
        #if os(WASI)
            // Single-threaded wasm: call directly, no serialization needed.
            return try extractLayout(dot: dot, engine: engine)
        #else
            // Dispatch synchronously to serialize access to the C library.
            let result: Result<GraphLayoutData, VError> = graphvizLibQueue.sync {
                do {
                    let data = try extractLayout(dot: dot, engine: engine)
                    return .success(data)
                } catch let error as VError {
                    return .failure(error)
                } catch {
                    // Unreachable (extractLayout only throws VError) but required:
                    // typed-throws catch narrowing does not apply inside this closure.
                    return .failure(.externalError("Graphviz layout failed: \(error)"))
                }
            }
            switch result {
            case .success(let data):
                return data
            case .failure(let error):
                throw error
            }
        #endif
    }

    // MARK: - Private

    private func extractLayout(dot: String, engine name: String) throws(VError) -> GraphLayoutData {
        guard let engine = GVLayoutEngine(graphvizName: name) else {
            let known = GVLayoutEngine.allCases.map { $0.graphvizName }.joined(separator: ", ")
            throw .externalError("Unknown layout engine \"\(name)\". Use one of: \(known)")
        }
        measureLabelWidth = LabelWidths.width(of:fontName:size:)
        do throws(GraphvizError) {
            let (layout, messages) = try withLayout(of: dot, engine: engine) { graph in
                layoutData(from: graph, clustersLaidOut: laysOutClusters(engine))
            }
            for message in messages {
                logger.warn("[Graphviz] \(message)")
            }
            return layout
        } catch {
            switch error {
            case .invalidDOT(let reason): throw .externalError("Failed to parse DOT source: \(reason)")
            case .layoutFailed(let reason): throw .externalError("Graphviz layout failed: \(reason)")
            case .noPath, .headTailMissing: throw .externalError("Graphviz layout failed")
            }
        }
    }

    private func layoutData(from graph: GVGraph, clustersLaidOut: Bool) -> GraphLayoutData {
        let bounds = graph.rect
        let graphHeight = bounds.origin.y + bounds.size.height

        let nodePositions = extractNodePositions(graph: graph, graphHeight: graphHeight)
        let edgeLayouts = extractEdgeLayouts(graph: graph, graphHeight: graphHeight)
        let groupLayouts = extractGroupLayouts(
            graph: graph, graphHeight: graphHeight, clustersLaidOut: clustersLaidOut)
        let (graphLabelPosition, graphLabelSize) = extractGraphLabel(
            graph: graph, graphHeight: graphHeight
        )

        let graphBoundingBox = VRect(
            origin: VPoint(x: bounds.origin.x, y: 0),
            size: VSize(width: bounds.size.width, height: bounds.size.height)
        )
        let rootLayout = GroupLayoutData(
            boundingBox: graphBoundingBox,
            labelPosition: graphLabelPosition,
            labelSize: graphLabelSize
        )

        return GraphLayoutData(
            nodePositions: nodePositions,
            edgeLayouts: edgeLayouts,
            rootLayout: rootLayout,
            groupLayouts: groupLayouts
        )
    }

    // MARK: - Node Extraction

    private func extractNodePositions(
        graph: GVGraph,
        graphHeight: Double
    ) -> [String: VPoint] {
        var positions: [String: VPoint] = [:]

        for node in graph.nodes {
            positions[node.name] = VPoint(x: node.pos.x, y: graphHeight - node.pos.y)
        }

        return positions
    }

    // MARK: - Edge Extraction

    private func extractEdgeLayouts(
        graph: GVGraph,
        graphHeight: Double
    ) -> [String: EdgeLayoutData] {
        var layouts: [String: EdgeLayoutData] = [:]

        for edge in graph.edges {
            if let key = value(.id, of: edge) {
                if let layout = extractSingleEdgeLayout(edge: edge, graphHeight: graphHeight) {
                    layouts[key] = layout
                }
            } else {
                logger.warn(
                    "[GraphvizLibLayoutEngine] Edge from '\(edge.tail.name)' has no `id` attribute; layout data discarded. The exporter emits an id on every edge — this edge likely came from hand-written DOT."
                )
            }
        }

        return layouts
    }

    private func extractSingleEdgeLayout(
        edge: GVEdge,
        graphHeight: Double
    ) -> EdgeLayoutData? {
        guard let path = try? edge.getPath() else {
            return nil
        }

        let splinePoints = path.map { VPoint(x: $0.x, y: graphHeight - $0.y) }
        guard !splinePoints.isEmpty else { return nil }

        let arrowHead = extractArrowHead(
            edge: edge,
            splinePoints: splinePoints,
            isHead: true,
            graphHeight: graphHeight
        )

        let arrowTail = extractArrowHead(
            edge: edge,
            splinePoints: splinePoints,
            isHead: false,
            graphHeight: graphHeight
        )

        let color = value(.color, of: edge)
        let style = value(.style, of: edge)
        let penwidthStr = value(.penwidth, of: edge)
        let penwidth = penwidthStr.flatMap { Double($0) }

        let label = labelData(edge.labelText, at: edge.labelPos, graphHeight: graphHeight)
        let headLabel = labelData(edge.headLabelText, at: edge.headLabelPos, graphHeight: graphHeight)
        let tailLabel = labelData(edge.tailLabelText, at: edge.tailLabelPos, graphHeight: graphHeight)

        return EdgeLayoutData(
            splinePoints: splinePoints,
            arrowHead: arrowHead,
            arrowTail: arrowTail,
            color: color,
            style: style,
            penwidth: penwidth,
            label: label,
            headLabel: headLabel,
            tailLabel: tailLabel
        )
    }

    // MARK: - Arrow Synthesis

    /// Default arrow length in points (matching Graphviz default).
    /// Computed, not stored: generic types can't have stored static properties.
    private static var arrowLength: Double { 10.0 }
    private static var arrowHalfWidth: Double { 3.5 }

    private func extractArrowHead(
        edge: GVEdge,
        splinePoints: [VPoint],
        isHead: Bool,
        graphHeight: Double
    ) -> ArrowHeadData? {
        let shapeName = (value(isHead ? .arrowhead : .arrowtail, of: edge) ?? "normal").lowercased()
        if shapeName == "none" { return nil }
        guard isHead ? edge.hasArrowHead : edge.hasArrowTail else { return nil }

        guard let rawTip = isHead ? edge.arrowHead : edge.arrowTail, splinePoints.count >= 2 else { return nil }
        let tip = VPoint(x: rawTip.x, y: graphHeight - rawTip.y)

        let neighbour = splinePoints[isHead ? splinePoints.count - 2 : 1]
        let dx = tip.x - neighbour.x
        let dy = tip.y - neighbour.y
        let length = (dx * dx + dy * dy).squareRoot()
        guard length > 0.001 else { return nil }
        let tangent = (dx: dx / length, dy: dy / length)

        let arrowColor = value(.color, of: edge) ?? "#000000"

        if shapeName == "dot" || shapeName == "odot" {
            let radius = Self.arrowLength / 2
            let center = VPoint(
                x: tip.x - tangent.dx * radius,
                y: tip.y - tangent.dy * radius
            )
            return ArrowHeadData(
                shape: .circle(center: center, radius: radius),
                color: arrowColor
            )
        }

        let perpDx = -tangent.dy
        let perpDy = tangent.dx

        let baseX = tip.x - tangent.dx * Self.arrowLength
        let baseY = tip.y - tangent.dy * Self.arrowLength

        let base1 = VPoint(
            x: baseX + perpDx * Self.arrowHalfWidth,
            y: baseY + perpDy * Self.arrowHalfWidth
        )
        let base2 = VPoint(
            x: baseX - perpDx * Self.arrowHalfWidth,
            y: baseY - perpDy * Self.arrowHalfWidth
        )

        return ArrowHeadData(
            shape: .polygon(points: [tip, base1, base2]),
            color: arrowColor
        )
    }

    // MARK: - Label Extraction

    private func labelData(_ text: String?, at position: GVPoint?, graphHeight: Double) -> LabelData? {
        guard let text, let position else { return nil }
        return LabelData(
            text: DotText.plain(text), position: VPoint(x: position.x, y: graphHeight - position.y))
    }

    // MARK: - Group/Cluster Extraction

    private func extractGroupLayouts(
        graph: GVGraph,
        graphHeight: Double,
        clustersLaidOut: Bool
    ) -> [String: GroupLayoutData] {
        var groupLayouts: [String: GroupLayoutData] = [:]
        extractSubgraphs(
            graph: graph, graphHeight: graphHeight, clustersLaidOut: clustersLaidOut, into: &groupLayouts)
        return groupLayouts
    }

    private func extractSubgraphs(
        graph: GVGraph,
        graphHeight: Double,
        clustersLaidOut: Bool,
        into layouts: inout [String: GroupLayoutData]
    ) {
        for sg in graph.subgraphs {
            let name = sg.name

            if name.hasPrefix("cluster_"),
                let rect = clustersLaidOut ? sg.rect : memberBox(of: sg)
            {
                let groupId = String(name.dropFirst("cluster_".count))

                let flippedOrigin = VPoint(
                    x: rect.origin.x,
                    y: graphHeight - rect.origin.y - rect.size.height
                )
                let boundingBox = VRect(
                    origin: flippedOrigin,
                    size: VSize(width: rect.size.width, height: rect.size.height)
                )

                let (labelPosition, labelSize) =
                    clustersLaidOut ? extractGraphLabel(graph: sg, graphHeight: graphHeight) : (nil, nil)

                layouts[groupId] = GroupLayoutData(
                    boundingBox: boundingBox,
                    labelPosition: labelPosition,
                    labelSize: labelSize
                )
            }

            extractSubgraphs(graph: sg, graphHeight: graphHeight, clustersLaidOut: clustersLaidOut, into: &layouts)
        }
    }

    /// What neato's own `compute_bb` gives a cluster whose edges are declared at
    /// the root, as `DotExporter` declares them; `nil` for a cluster with no nodes.
    private func memberBox(of cluster: GVGraph) -> GVRect? {
        var box: GVRect?
        for node in cluster.nodes {
            let r = node.rect
            box =
                box.map { b in
                    let minX = min(b.origin.x, r.origin.x)
                    let minY = min(b.origin.y, r.origin.y)
                    let maxX = max(b.origin.x + b.size.width, r.origin.x + r.size.width)
                    let maxY = max(b.origin.y + b.size.height, r.origin.y + r.size.height)
                    return GVRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
                } ?? r
        }
        return box
    }

    // MARK: - Graph Label Extraction

    private func extractGraphLabel(
        graph: GVGraph,
        graphHeight: Double
    ) -> (VPoint?, VSize?) {
        (
            graph.labelPos.map { VPoint(x: $0.x, y: graphHeight - $0.y) },
            graph.labelSize.map { VSize(width: $0.width, height: $0.height) }
        )
    }

    // MARK: - Attribute Helpers

    private func value(_ attribute: GVEdgeParameters, of edge: GVEdge) -> String? {
        let value = edge.get(attribute)
        return value.isEmpty ? nil : value
    }
}

extension GraphvizLibLayoutEngine where Logger == NoOpLogger {
    /// Convenience that logs nothing. `Logger` is inferred as `NoOpLogger`;
    /// the exporter still has to be supplied, since this module deliberately
    /// does not know which one exists. Used by tests.
    public init() {
        self.init(logger: NoOpLogger())
    }
}
