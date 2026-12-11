/// The part of a [[Quality report]] a message belongs to.
public enum QualityReportPart: String, VProtocol {
    case model
    case view
    case drawing
}

public struct QualityReport {
    /// What the checks said about the model, the same in every view.
    public let model: [MessageWithSeverity]
    /// About the one view rendered.
    public let view: [MessageWithSeverity]
    /// About what the layout made of that view.
    public let drawing: [MessageWithSeverity]

    public init(
        model: [MessageWithSeverity], view: [MessageWithSeverity] = [], drawing: [MessageWithSeverity] = []
    ) {
        self.model = model
        self.view = view
        self.drawing = drawing
    }

    public var messages: [MessageWithSeverity] { model + view + drawing }

    public var parts: [(part: QualityReportPart, messages: [MessageWithSeverity])] {
        [(.model, model), (.view, view), (.drawing, drawing)]
    }

    public var errors: [MessageWithSeverity] {
        messages.filter { $0.severity == .error }
    }

    public var warnings: [MessageWithSeverity] {
        messages.filter { $0.severity == .warning }
    }

    public var infos: [MessageWithSeverity] {
        messages.filter { $0.severity == .info }
    }

    public var isClean: Bool {
        errors.isEmpty && warnings.isEmpty
    }

    /// Human-readable formatted output. Returns nil if no messages.
    public func formatted() -> String? {
        let sections = [
            section("Quality metrics:", infos), section("Warnings:", warnings), section("Errors:", errors),
        ].compactMap { $0 }
        return sections.isEmpty ? nil : sections.joined(separator: "\n\n")
    }

    private func section(_ heading: String, _ messages: [MessageWithSeverity]) -> String? {
        guard !messages.isEmpty else { return nil }
        return ([heading] + messages.map { "- \($0.message)" }).joined(separator: "\n")
    }
}
