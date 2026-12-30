import VGraph

extension TransformStep.Id {
    public static var findImages: Self { "findImages" }
}

extension DisplayPipeline {
    /// The author's, then the image's own.
    static func drawnSize(of node: Node, in graph: VGraph, found: ImageFile?) -> VSize {
        (try? graph.get(node: node, attribute: Attributes.Node.imageSize))?.size ?? found?.size ?? ImageSize.unknown
    }

    public static func findImages(in images: some ForReadImages) -> TransformStep {
        TransformStep(.findImages) { (graph: VGraph) throws(VError) in
            var result = graph
            for node in graph.nodes where graph.showsImage(node) {
                let found = graph.imageAddress(of: node).flatMap { images.image(at: $0) }
                let size = drawnSize(of: node, in: graph, found: found)
                let captioned = graph.label(of: .node(node))?.isEmpty == false
                result = try result.setting(
                    node: node, attribute: Attributes.Node.style(Notations.Images.look(drawnAt: size, captioned: captioned)))
                result = try result.setting(node: node, attribute: Attributes.Node.imageData(found?.dataAddress ?? ""))
            }
            return result
        }
    }
}
