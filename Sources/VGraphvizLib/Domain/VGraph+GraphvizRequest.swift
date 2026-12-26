import VGraph

// Graphviz has no direction that puts the root in the middle, so what it is asked
// instead is decided here, once for the DOT that is written and the layout that is
// read back (ADR-0047).

extension VGraph {
    var layoutEngineName: String {
        let named: String = (try? get(graphAttribute: Attributes.Group.layoutEngine)) ?? "dot"
        return named == "dot" && isRadial ? "neato" : named
    }

    var curvesItsLines: Bool { isRadial && leavesLinesToDirection }

    /// The edges given head to tail, so that Graphviz ranks them the other way:
    /// a [[Back link]] (ADR-0042), and what runs leftwards from the centre.
    var edgesGivenReversed: Set<Edge.Id> {
        let left = edgesRunningLeft
        return Set(edges.filter { isBackLink($0.id) != left.contains($0.id) }.map { $0.id })
    }

    private var isRadial: Bool { (try? get(attribute: Attributes.Group.layoutDirection)) == .radial }
}
