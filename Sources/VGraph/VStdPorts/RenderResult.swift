// In the core rather than in App because `VForEditAGraphVisually` names it, and
// a port declared in the core cannot reach forward into App for its types.

public struct RenderResult<Drawing> {
    /// The artifact `ForRenderAGraph.serialize` wrote — what is saved or shipped.
    /// Written each time it is read: a pane that draws on every edit saves only now and then.
    public var rendered: String { serialize() }
    private let serialize: () -> String

    /// What `rendered` was serialised from, for a pane that mounts it.
    public let drawing: Drawing

    public let qualityReport: QualityReport

    public init(rendered: @autoclosure @escaping () -> String, drawing: Drawing, qualityReport: QualityReport) {
        self.serialize = rendered
        self.drawing = drawing
        self.qualityReport = qualityReport
    }
}
