/// Which loops get a [[Loop marker]]: in a Causal Loop Diagram (ADR-0028), or on
/// the back links of a tree, where only all or none applies (ADR-0042).
public enum LoopMarkers: EnumAttributeType {
    /// Every loop, shortest first, up to the search's cap.
    case all
    /// A set of loops that together cover every link on a loop.
    case independent
    case none

    public var value: String {
        switch self {
        case .all: return "all"
        case .independent: return "independent"
        case .none: return "none"
        }
    }

    public var readableName: String {
        switch self {
        case .all: return "All loops"
        case .independent: return "Independent loops"
        case .none: return "No loop markers"
        }
    }

    /// Stored and written as the VGL value: `loopmarkers: independent`.
    public var alias: String { value }

    public static let typeName: String = "LoopMarkers"

    /// The loops of `search` to mark.
    func selecting(from search: TypedGraph.Graph.LoopSearch) -> [TypedGraph.Graph.Loop] {
        switch self {
        case .all: return search.loops
        case .independent: return search.independentLoops
        case .none: return []
        }
    }
}

extension Attributes.Group {
    public static let loopMarkers = TypedAttributeDefinition<LoopMarkers>(
        id: "graph.loopMarkers",
        name: "loopMarkers",
        description: "Which loops get a marker: all, independent (Causal Loop Diagrams only) or none",
        defaultValue: .all,
        target: .group
    )
}

extension VGraph {
    /// Only a notation that records its loops before folding marks any — today,
    /// the Causal Loop Diagram.
    public var marksLoops: Bool {
        NotationRegistry.entry(for: notationName)?.step?.id == .recordLoops
    }

    public var loopMarkerChoices: [LoopMarkers] {
        marksLoops ? LoopMarkers.allCases : drawsBackLinks ? [.all, .none] : []
    }

    public var loopMarkers: LoopMarkers {
        (try? get(attribute: Attributes.Group.loopMarkers)) ?? .all
    }
}
