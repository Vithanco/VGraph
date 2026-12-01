// See ADR-0015.
//
// One renderer exists, and the port is all the seam it needs. This target does
// two jobs, though, and a second renderer (Canvas, CoreGraphics, PNG) would want
// only one of them:
//
// - Placement: where labels, markers, badges and the watermark go, clear of
//   nodes and of each other. `SVGRenderQueries` (bounds, the rects to avoid,
//   badge anchors), `VSVGEdge.endLabel` (an end label sliding off its node),
//   `WatermarkRenderer.placement`, `CLDOverlayProvider.freeSpot`,
//   `TimelineOverlayProvider.timelineLayout`, the stacking in `VSVGNodeLayout`.
// - Emission: turning that into SVG. `VSVGNode` and its emitter, `VSVGBuilder`,
//   `SVGBuilder`, `VSVGDefs`, `IconRenderer`, `SVGHoverStyles`, `SVGThemeColor`,
//   `SVGElementId`, `SVGStyleValues`.
//
// The overlay providers and `VSVGNodeLayout` do both in one function. When a
// second renderer is real, move placement into a renderer-neutral target that
// yields positioned shapes and text, and keep emission here. `serialize` returns
// `String`, so a binary renderer also needs an associated artifact type on the
// port. Split sooner if testing placement through SVG snapshots starts to hurt.

import VGraph

/// `Sendable` is spelled out rather than inferred: a `public` struct does not get
/// the conformance across a module boundary, and every consumer is in another one.
public struct VSVGRenderer<Logger: ForLogMessages>: ForRenderAGraph, Sendable {
    private let logger: Logger
    private let overlayProviders: [String: NotationOverlayEntry]

    public init(
        logger: Logger,
        overlayProviders: [String: NotationOverlayEntry] = NotationOverlayRegistry.default
    ) {
        self.logger = logger
        self.overlayProviders = overlayProviders
    }

    public func draw(graph: VGraph, darkMode: Bool, interactive: Bool) throws(VError) -> VSVGNode {
        try VSVGGraph.render(
            graph: graph, darkMode: darkMode, logger: logger,
            overlayProviders: overlayProviders, interactive: interactive)
    }

    /// The VGL envelope is spliced into the string rather than built into the
    /// tree: it is CDATA, which the IR does not model, and keeping it on this
    /// side is what lets the tree stay entirely mountable (ADR-0015 F1). Only
    /// Save SVG and document re-opening need it; the mounted preview does not.
    public func serialize(_ drawing: VSVGNode, sourceVGL: String?) -> String {
        let svg = drawing.render()
        guard let sourceVGL else { return svg }
        return SVGBuilder.embedVGL(sourceVGL, in: svg)
    }

    /// `serialize` embeds it as CDATA in `<metadata>`; `SVGBuilder` owns both ends
    /// so the mint and the parse cannot drift.
    public func sourceVGL(from rendered: String) -> String? {
        SVGBuilder.extractVGL(from: rendered)
    }

    public func isArtifact(_ text: String) -> Bool {
        let start = text.drop(while: { $0 == " " || $0 == "\n" || $0 == "\r" || $0 == "\t" })
        return start.hasPrefix("<svg") || start.hasPrefix("<?xml")
    }
}
