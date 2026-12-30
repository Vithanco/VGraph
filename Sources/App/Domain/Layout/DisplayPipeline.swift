// The order in which a graph is prepared for rendering.
//
// This is domain knowledge, not platform knowledge, so it is defined **once,
// here** — not reassembled by each composition root. It previously lived in
// three hand-written copies (CLI, MCP, WASM) which had drifted: MCP applied
// group folding but not the notation phase, so the MCP server rendered
// notations and `vnotation` blocks differently from the CLI and the web
// editor. One definition makes that class of bug impossible.
//
// Composition roots inject only what is genuinely platform-specific: the
// logger, the renderer, and the layout engine.

import VGraph

public enum DisplayPipeline {
    /// In dependency order, so a mis-ordering fails loudly rather than producing
    /// silent zero-sized nodes.
    public static var sizingSteps: [TransformStep] {
        [
            assembleNodeStyles,
            applyTextWrapping,
            calculateNodeTextDimensions,
            extractNodeShape,
            calculateNodeDimensions,
        ]
    }

    public static var sizingStepIds: [TransformStep.Id] { sizingSteps.map { $0.id } }

    public static func preLayoutSteps(images: some ForReadImages) -> [TransformStep] {
        Notations.extensionSteps + [findImages(in: images)] + sizingSteps
    }

    /// All five sizing ids, not just the last: the prerequisite check takes no transitive
    /// closure, and the sizing chain has two roots. App decides where layout sits in
    /// the order; the port still decides how it works.
    public static func layoutStep(_ layout: @escaping GraphTransform) -> TransformStep {
        TransformStep(.layoutGraph, requires: sizingStepIds) { (graph: VGraph) throws(VError) in
            try layout(graph)
        }
    }

    public static func fullSteps(layout: @escaping GraphTransform, images: some ForReadImages) -> [TransformStep] {
        stepsToPositions(layout: layout, images: images) + [layoutStep(layout), curveBranches, fitEdgeEnds]
    }

    public static func stepsToPositions(layout: @escaping GraphTransform, images: some ForReadImages) -> [TransformStep] {
        let arranging: GraphTransform = { graph throws(VError) in try layout(graph).curvingBranches() }
        return preLayoutSteps(images: images) + [positionNodes(arranging: arranging)]
    }

    /// `layout` is typically an injected `ForLayoutAGraph` engine's `layout(graph:)`.
    public static func full(layout: @escaping GraphTransform, images: some ForReadImages) -> GraphTransform {
        TransformStep.pipeline(fullSteps(layout: layout, images: images))
    }
}
