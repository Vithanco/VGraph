import VGraph

extension TransformStep.Id {
    public static var curveBranches: Self { "curveBranches" }
}

extension DisplayPipeline {
    /// Before `fitEdgeEnds`, which must see the lines as they are drawn.
    public static var curveBranches: TransformStep {
        TransformStep(.curveBranches, requires: [.layoutGraph]) { (graph: VGraph) throws(VError) in
            try graph.curvingBranches()
        }
    }
}
