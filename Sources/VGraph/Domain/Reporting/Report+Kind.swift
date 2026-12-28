extension Report {
    /// The raw value is the name a host asks by.
    public enum Kind: String, CaseIterable, Sendable {
        case standard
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

        public var takesNodeTypes: Bool { self == .standard || self == .overview || self == .details }
        public var takesReach: Bool { self == .standard || self == .details }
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
        let reach = parameters.reach ?? .upstream(.all)
        switch kind {
        case .standard:
            let usual = Notations.compiledEntry(of: self)?.reportedNodeTypes ?? []
            let types = try neededNodeTypes(named: parameters.nodeTypes, for: kind, otherwise: usual)
            return try standardReport(of: types, reach: reach, figures: figures)
        case .review:
            guard let review = Review(of: self) else { throw VError.notReviewable }
            return review.report
        case .findings:
            return try findingsReport(figures: figures)
        case .overview:
            return try overviewReport(of: try nodeTypes(named: parameters.nodeTypes), figures: figures)
        case .details:
            let types = try neededNodeTypes(named: parameters.nodeTypes, for: kind)
            return try detailsReport(of: types, reach: reach, figures: figures)
        }
    }

    private func neededNodeTypes(named names: [String], for kind: Report.Kind, otherwise usual: [NodeType] = []) throws(VError) -> [NodeType] {
        let asked = try nodeTypes(named: names)
        let types = asked.isEmpty ? usual : asked
        guard !types.isEmpty else { throw VError.reportNeedsNodeTypes(report: kind.rawValue, available: namesOfNodeTypes) }
        return types
    }

    private func nodeTypes(named names: [String]) throws(VError) -> [NodeType] {
        try names.uniqued().map { (name) throws(VError) in
            guard namesOfNodeTypes.contains(name) else { throw VError.unknownNodeType(name, available: namesOfNodeTypes) }
            return NodeType(rawValue: name)
        }
    }

    private var namesOfNodeTypes: [String] {
        nodeTypes.filter { !$0.isUnknown }.map { $0.id }
    }
}
