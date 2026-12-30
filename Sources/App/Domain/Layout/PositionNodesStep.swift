import VGraph

extension TransformStep.Id {
    public static var positionNodes: Self { "positionNodes" }
}

extension DisplayPipeline {
    /// Gives every node of a [[Manual layout]] a position, so that the engine
    /// has nothing left to arrange. Without a single position there is nothing to
    /// stay near, and the engine's arrangement is the better start.
    public static func positionNodes(arranging: @escaping GraphTransform) -> TransformStep {
        TransformStep(.positionNodes, requires: sizingStepIds) { (graph: VGraph) throws(VError) in
            guard graph.isLaidOutByHand, graph.nodes.contains(where: { graph.position(of: $0) == nil }) else { return graph }
            guard graph.nodes.contains(where: { graph.position(of: $0) != nil }) else {
                let arranged = try arranging(try graph.setting(graphAttribute: Attributes.Group.layout(.auto)))
                return try graph.positioning(arranged.drawnCorners())
            }
            return try graph.positioningNewNodes()
        }
    }
}
