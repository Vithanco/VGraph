// See ADR-0015, and docs/hexagonal-architecture.md for where a second renderer
// would split this target.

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

    /// `serialize` embeds VGL as CDATA in `<metadata>`; `SVGBuilder` owns both
    /// ends so the mint and the parse cannot drift. Any SVG is this format, and
    /// leads with whitespace or an XML prologue as often as not.
    public func recognize(_ text: String) -> Recognition {
        if let vgl = SVGBuilder.extractVGL(from: text) { return .document(vgl: vgl, images: SVGBuilder.extractImages(from: text)) }
        let start = text.drop(while: { $0 == " " || $0 == "\n" || $0 == "\r" || $0 == "\t" })
        return start.hasPrefix("<svg") || start.hasPrefix("<?xml") ? .picture : .notRendered
    }
}
