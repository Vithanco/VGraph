extension NodeType {
    public static let andJunctor = NodeType(rawValue: "AndJunctor")
    public static let orJunctor = NodeType(rawValue: "OrJunctor")

    /// `AND` and `OR` are how a Prerequisite Tree and older `vnotation`s spell them.
    public var isAnd: Bool { self == .andJunctor || id == "AND" }
    public var isOr: Bool { self == .orJunctor || id == "OR" }
    public var isJunctor: Bool { isAnd || isOr }
}

extension VGraph {
    func isJunctor(_ node: Node) -> Bool { (try? nodeType(for: node))?.isJunctor == true }
}
