/// What makes a node type a [[Junctor]], and which one (ADR-0043). Separate from
/// `addsToNeighborhood`, which an equation's `=` shares with junctors.
public enum Connective: EnumAttributeType {
    case none
    case and
    case or

    public var value: String {
        switch self {
        case .none: return "none"
        case .and: return "and"
        case .or: return "or"
        }
    }

    public var readableName: String {
        switch self {
        case .none: return "None"
        case .and: return "AND"
        case .or: return "OR"
        }
    }

    /// Stored and written as the VGL value: `connective: and`.
    public var alias: String { value }

    public static let typeName: String = "Connective"
}

/// Which end of an edge is the result: causes point at their effect, while an
/// Evaporating Cloud or a BBS points from an objective at what it needs.
public enum ResultEnd: EnumAttributeType {
    case head
    case tail

    public var value: String {
        switch self {
        case .head: return "head"
        case .tail: return "tail"
        }
    }

    public var readableName: String {
        switch self {
        case .head: return "Head"
        case .tail: return "Tail"
        }
    }

    /// Stored and written as the VGL value: `resultEnd: tail`.
    public var alias: String { value }

    public static let typeName: String = "ResultEnd"

    var edgeEnd: VEdgeEnd {
        switch self {
        case .head: return .to
        case .tail: return .from
        }
    }
}
