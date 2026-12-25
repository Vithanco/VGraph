extension Report {
    /// The raw value is the name a host asks by.
    public enum Kind: String, CaseIterable, Sendable {
        case review
        case findings

        public init(named name: String) throws(VError) {
            guard let kind = Kind(rawValue: name) else {
                throw VError.unknownReport(name, available: Kind.allCases.map { $0.rawValue })
            }
            self = kind
        }
    }
}

extension VGraph {
    /// Without `figures` they are not even made: narrowing a large graph takes seconds.
    public func report(_ kind: Report.Kind, figures: Bool = true) throws(VError) -> Report {
        switch kind {
        case .review:
            guard let review = Review(of: self) else { throw VError.notReviewable }
            return review.report
        case .findings:
            return try findingsReport(figures: figures)
        }
    }
}
