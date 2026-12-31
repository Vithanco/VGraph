extension Notations {

    /// Adds photos and drawings to any notation: ADR-0051.
    public struct Images: NotationExtension {

        public static let image: NodeType = NodeType(rawValue: "Image")

        public struct NodeTypes: NotationNodeTypes {
            public static var all: [NodeType] { [Notations.Images.image] }
        }

        public struct EdgeTypes: NotationEdgeTypes {
            /// Edge types are generated per node type in `edgeContent(given:)`.
            public static var all: [EdgeType] { [] }
        }

        public static var values: [TypeValues] {
            [.preset(image, look(drawnAt: ImageSize.unknown, captioned: true), fontWeight: .medium)]
        }

        public static func edgeContent(given nodeTypes: [NodeType]) -> NotationContent {
            NotationContent(
                edgeTypes: nodeTypes.filter { !$0.isUnknown && $0 != image }.map { source in
                    EdgeType(id: "shows__\(source.id)", from: source, to: image)
                })
        }

        public static func look(drawnAt size: VSize, captioned: Bool) -> NodeStyleLayout {
            captioned ? .vertical([.image(size), .nodeText(color: .ink)], spacing: 5) : .image(size)
        }
    }
}

extension VGraph {
    public func showsImage(_ node: Node) -> Bool {
        (try? nodeType(for: node)) == Notations.Images.image
    }

    public func imageAddress(of node: Node) -> ImageAddress? {
        guard showsImage(node) else { return nil }
        return ImageAddress(value(Attributes.Node.image, of: node))
    }

    public var imageAddresses: Set<ImageAddress> { Set(nodes.compactMap { imageAddress(of: $0) }) }

    func value(_ attribute: TypedAttributeDefinition<String>, of node: Node) -> String {
        (try? get(node: node, attribute: attribute)) ?? ""
    }
}
