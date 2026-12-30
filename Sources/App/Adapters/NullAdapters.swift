// Stand-ins for capabilities a given configuration does not have.

import VGraph

public struct NullRenderer: ForRenderAGraph {
    /// It writes nothing, so nothing is its output — an answer rather than
    /// `.notImplemented`, because being handed text is not a missing capability.
    public func recognize(_ text: String) -> Recognition { .notRendered }

    public init() {}

    public func draw(graph: VGraph, darkMode: Bool, interactive: Bool) throws(VError) -> Never {
        throw VError.notImplemented("No renderer available")
    }

    public func serialize(_ drawing: Never, sourceVGL: String?) -> String {}
}

public struct NullLayoutEngine: ForLayoutAGraph {
    public init() {}

    public func layout(graph: VGraph) throws(VError) -> VGraph {
        throw VError.notImplemented("No layout engine available")
    }
}

/// Finds nothing, so each [[Image]] is drawn as the box that says what is missing.
public struct NullImages: ForReadImages {
    public init() {}

    public func image(at address: ImageAddress) -> ImageFile? { nil }
}

/// Nobody is watching the document. The configuration of every driver that
/// moves both its views from one place — which is all of them today — and of a
/// session with no views at all (CLI, MCP, tests).
public struct NullDocumentObserver: ForObserveDocumentChanges {
    public init() {}

    public func documentChanged() {}
}

/// Unlike the others, returns rather than throws: highlighting is presentation,
/// so its absence is not an error.
public struct NullHighlighter: ForHighlightVGL {
    public init() {}

    public func lexicalHighlightHTML(source: String) -> String { source }

    public func semanticHighlightHTML(source: String, report: QualityReport?) -> String { source }
}
