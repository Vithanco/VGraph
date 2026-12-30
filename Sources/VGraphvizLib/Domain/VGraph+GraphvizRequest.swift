import VGraph

// Graphviz has no direction that puts the root in the middle, so what it is asked
// instead is decided here, once for the DOT that is written and the layout that is
// read back (ADR-0047).

extension VGraph {
    var layoutEngineName: String {
        // The one engine that keeps the positions it is given.
        guard !isLaidOutByHand else { return "neato" }
        let named: String = (try? get(graphAttribute: Attributes.Group.layoutEngine)) ?? "dot"
        return named == "dot" && isRadial ? "neato" : named
    }

    /// What neato is to draw where the author leaves it open. By hand that is
    /// straight lines, which `LinesAroundNodes` then leads around what is in between.
    var linesOfItsOwn: String? {
        guard isLaidOutByHand else { return isRadial && leavesLinesToDirection ? "curved" : nil }
        // Where nodes leave no room for a line, Graphviz draws them all straight, and complains.
        let named = (try? get(attribute: Attributes.Group.splines)) ?? ""
        return leavesLinesToDirection || leavesNoRoomForLines && named != "none" ? "line" : nil
    }

    static var roomForLines: Int { 2 }

    private var leavesNoRoomForLines: Bool {
        let room = Double(Self.roomForLines) + 1
        return VRect.anyIntersect(nodes.compactMap { boxAtPosition(of: $0)?.grown(by: room) })
    }

    /// The edges given head to tail, so that Graphviz ranks them the other way:
    /// a [[Back link]] (ADR-0042), and what runs leftwards from the centre.
    var edgesGivenReversed: Set<Edge.Id> {
        let left = edgesRunningLeft
        return Set(edges.filter { isBackLink($0.id) != left.contains($0.id) }.map { $0.id })
    }

    private var isRadial: Bool { (try? get(attribute: Attributes.Group.layoutDirection)) == .radial }
}

extension VRect {
    static func anyIntersect(_ boxes: [VRect]) -> Bool {
        boxes.indices.contains { index in boxes[(index + 1)...].contains { $0.intersects(boxes[index]) } }
    }
}
