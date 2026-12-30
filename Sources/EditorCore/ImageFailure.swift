import App
import VGraph

/// A web address that gave no image when its reader asked for it. Known to the editor
/// alone: nothing else loads from the web, so no quality check can find it.
public struct ImageFailure: Equatable, Sendable {
    public enum Reason: Equatable, Sendable {
        case notFound
        case refused
    }

    public let node: String
    public let url: String
    public let reason: Reason

    public init(node: String, url: String, reason: Reason) {
        self.node = node
        self.url = url
        self.reason = reason
    }

    /// `nil` once the node names another image, or is gone.
    public func warning(in session: some ForEditAGraphVisually) -> MessageWithSeverity? {
        guard session.imageAddress(of: node) == .web(url) else { return nil }
        let name = session.label(of: node) ?? node
        let problem =
            switch reason {
            case .notFound: "no image was found at \(url). Correct the address, or click the box to choose a file"
            case .refused: "\(url) may not be copied by other websites. Save the picture, then click the box to choose the file"
            }
        return MessageWithSeverity(message: "\"\(name)\": \(problem)", severity: .warning, target: .node(node))
    }
}

public func report(
    _ report: QualityReport, adding failures: [ImageFailure], in session: some ForEditAGraphVisually
) -> QualityReport {
    QualityReport(
        model: report.model + failures.compactMap { $0.warning(in: session) }, view: report.view, drawing: report.drawing)
}
