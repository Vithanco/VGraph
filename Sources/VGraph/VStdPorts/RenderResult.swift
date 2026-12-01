// In the core rather than in App because `VForEditAGraphVisually` names it, and
// a port declared in the core cannot reach forward into App for its types.

public struct RenderResult<Drawing> {
    /// The artifact `ForRenderAGraph.serialize` wrote — what is saved or shipped.
    public let rendered: String

    /// What `rendered` was serialised from, for a pane that mounts it.
    public let drawing: Drawing

    public let qualityReport: QualityReport

    public init(rendered: String, drawing: Drawing, qualityReport: QualityReport) {
        self.rendered = rendered
        self.drawing = drawing
        self.qualityReport = qualityReport
    }
}
