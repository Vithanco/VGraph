extension Report {
    /// The raw value is the name a host asks by.
    public enum Kind: String, CaseIterable, Sendable {
        case review
        case findings
        case overview
        case details

        public init(named name: String) throws(VError) {
            guard let kind = Kind(rawValue: name) else {
                throw VError.unknownReport(name, available: Kind.allCases.map { $0.rawValue })
            }
            self = kind
        }

        public var takesNodeTypes: Bool { self == .overview || self == .details }
        public var takesReach: Bool { self == .details }
    }

    public struct Parameters: Sendable {
        public let nodeTypes: [String]
        public let reach: Selector.Reach?

        public init(nodeTypes: [String] = [], reach: Selector.Reach? = nil) {
            self.nodeTypes = nodeTypes
            self.reach = reach
        }
    }
}

extension VGraph {
    /// Without `figures` they are not even made: narrowing a large graph takes seconds.
    public func report(_ kind: Report.Kind, _ parameters: Report.Parameters = .init(), figures: Bool = true) throws(VError) -> Report {
        guard kind.takesNodeTypes || parameters.nodeTypes.isEmpty else {
            throw VError.reportTakesNo(parameter: "node types", report: kind.rawValue)
        }
        guard kind.takesReach || parameters.reach == nil else {
            throw VError.reportTakesNo(parameter: "reach", report: kind.rawValue)
        }
        switch kind {
        case .review:
            guard let review = Review(of: self) else { throw VError.notReviewable }
            return review.report
        case .findings:
            return try findingsReport(figures: figures)
        case .overview:
            return try overviewReport(of: try nodeTypes(named: parameters.nodeTypes), figures: figures)
        case .details:
            let types = try nodeTypes(named: parameters.nodeTypes)
            guard !types.isEmpty else { throw VError.reportNeedsNodeTypes(report: kind.rawValue, available: namesOfNodeTypes) }
            return try detailsReport(of: types, reach: parameters.reach ?? .upstream(.all), figures: figures)
        }
    }

    private func nodeTypes(named names: [String]) throws(VError) -> [NodeType] {
        try names.uniqued().map { (name) throws(VError) in
            guard namesOfNodeTypes.contains(name) else { throw VError.unknownNodeType(name, available: namesOfNodeTypes) }
            return NodeType(rawValue: name)
        }
    }

    private var namesOfNodeTypes: [String] {
        nodeTypes.map { $0.id }.filter { !$0.hasPrefix(NodeType.unknownPrefix) }
    }
}
