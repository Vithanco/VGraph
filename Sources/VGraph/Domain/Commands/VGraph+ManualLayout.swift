// The commands of a [[Manual layout]]: ADR-0049.

extension VGraph {
    public func laidOutByHand(at corners: [Node: VPoint]) throws(VError) -> VGraph {
        try setting(graphAttribute: Attributes.Group.layout(.manual)).positioning(corners)
    }

    /// Without positions: kept but unused, they would come back stale on the next switch.
    public func laidOutAutomatically() throws(VError) -> VGraph {
        try setting(graphAttribute: Attributes.Group.layout(.auto)).withoutPositions(nodes)
    }

    func withoutPositions(_ nodes: [Node]) throws(VError) -> VGraph {
        let keys = nodes.filter { position(of: $0) != nil }.map { ItemKey($0) }
        return updatedSelfWith(
            attributeStore: try attributeStore.removing(Attributes.Node.position.id, for: keys, in: .model, chains: self))
    }

    // MARK: - Moving by hand

    /// Includes the groups that already hold these: there, only the position changes.
    public func repositionDestinations(
        for ids: [String], notationBreak: VNotationBreak = .forbidden
    ) -> [String] {
        guard isLaidOutByHand, !ids.isEmpty else { return [] }
        return (groups + [Group.root]).filter { landing in
            joining(ids, landing: landing).allSatisfy { canMove($0, into: landing, notationBreak: notationBreak) }
        }.map { $0.id.id }.sorted()
    }

    public func repositioning(
        _ ids: [String], by offset: VPoint, into landing: String, notationBreak: VNotationBreak = .forbidden
    ) throws(VError) -> VGraph {
        guard repositionDestinations(for: ids, notationBreak: notationBreak).contains(landing) else {
            throw VError.commandUnavailable(.move, target: landing)
        }
        let carried = try ids.folding(Set<Node>()) { (nodes, id) throws(VError) in
            switch resolveCommandTarget(id: id) {
            case .node(let node): return nodes.union([node])
            case .group(let group): return nodes.union(try allContent(of: group).nodes)
            case .edge, nil: return nodes
            }
        }
        let corners = carried.reduce(into: [Node: VPoint]()) { corners, node in
            corners[node] = position(of: node).map { ($0 + offset).inWholePoints }
        }
        let moved = try positioning(corners)
        let joining = joining(ids, landing: Group(rawValue: landing))
        return joining.isEmpty ? moved : try moved.moving(joining, into: landing, notationBreak: notationBreak)
    }

    /// Dropped on what is being carried, nothing changes its group.
    private func joining(_ ids: [String], landing: Group) -> [String] {
        let around = groupAncestry(from: landing).map { $0.id.id }
        guard !ids.contains(where: { around.contains($0) }) else { return [] }
        return ids.filter { parentOfElement($0) != landing }
    }

    // MARK: - Nodes that come in

    /// At the top level a paste keeps its arrangement, just off what is there.
    /// In a group it would drag the frame to wherever it was copied from, and an
    /// automatic diagram has no use for positions.
    public func settlingPasted(besides existing: [Node], in group: Group?) throws(VError) -> VGraph {
        let known = Set(existing)
        let pasted = nodes.filter { !known.contains($0) }
        guard isLaidOutByHand, (group ?? .root) == .root else { return try withoutPositions(pasted) }
        let taken = Set(existing.compactMap { position(of: $0) })
        let corners = pasted.reduce(into: [Node: VPoint]()) { corners, node in corners[node] = position(of: node) }
        let beside =
            (1...existing.count + 1).lazy.map { VPoint(x: 24, y: 24) * Double($0) }
            .first { offset in !corners.values.contains { taken.contains($0 + offset) } } ?? .zero
        return try positioning(corners.mapValues { $0 + beside })
    }

    public func takingPositions(from other: VGraph) throws(VError) -> VGraph {
        try positioning(
            nodes.reduce(into: [:]) { corners, node in
                guard position(of: node) == nil, other.has(node: node) else { return }
                corners[node] = other.position(of: node)
            })
    }

    /// A folded group hides its nodes' positions, and a new one has to be found for each.
    public func unfoldingAll() throws(VError) -> VGraph {
        try writing(groups.map { (key: ItemKey($0), attribute: Attributes.Group.isFolded(false)) })
    }
}
