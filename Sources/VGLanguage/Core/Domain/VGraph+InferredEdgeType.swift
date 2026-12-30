import VGraph

extension VGraph {
    /// The type of an edge written without one, or `nil` when it has to be written.
    /// A type the document declares beats one of the notation it extends, so a type
    /// added to a built-in notation later changes no existing document.
    func inferredEdgeType(from: NodeType, to: NodeType) -> EdgeType? {
        let possible = edgeTypes(holdingFrom: from, to: to)
        guard possible.count > 1 else { return possible.first }
        guard let base = notationDefinition.extends.flatMap({ NotationRegistry.entry(for: $0) }) else { return nil }
        let own = possible.filter { type in !type.isUnknown && !base.has(edgeType: type.id) }
        return own.count == 1 ? own.first : nil
    }
}

extension NotationEntry {
    func has(edgeType: EdgeType.Id) -> Bool { edgeTypeDefinitions.contains { $0.edgeType.id == edgeType } }
}
