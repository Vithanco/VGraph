extension Notations {

    public struct MindMap: NotationDeclaration {

        public static var namedQualityChecks: [QualityCheckSpec] { [.noParallelEdges] }
        public static let id: Identifier<Notation> = .init(rawValue: "MindMap")
        public static let description =
            "Collects thoughts around one Topic, as a tree that branches as far as you like."

        // MARK: - Self-description

        public static let purpose: String = """
            A Mind Map breaks a Topic down into a hierarchy of thoughts. The major ideas hang \
            directly on the Topic, and other ideas branch out from those, much like a tree from \
            its trunk. A line says only that one thought belongs to another, so there is nothing \
            to decide while writing. Where it matters how two thoughts relate, use a notation \
            whose links have a meaning, such as IBIS or a Concept Map.
            """

        public static let whenToUse: [String] = [
            "First analysis of anything: writing down what comes to mind before deciding on a structure.",
            "Taking notes from a book or a talk, following its own outline.",
            "Capturing a discussion (IBIS is good for this too, and keeps the arguments apart).",
            "Collecting everything that belongs to a plan, such as a trip or an event.",
        ]

        public static let history: String = """
            Tony Buzan coined the term Mind Map and made Mind Maps popular from the 1970s on. \
            Diagrams that branch out from a central idea are much older.
            """

        public static let references: [NotationReference] = [
            NotationReference(title: "Mind map (Wikipedia)", url: "https://en.wikipedia.org/wiki/Mind_map"),
            NotationReference(title: "Tony Buzan (Wikipedia)", url: "https://en.wikipedia.org/wiki/Tony_Buzan"),
        ]

        // Color palette — Vithanco Diagram Style Guide §03
        public static let topicFill = SemanticColor(id: "mindmap.topic.fill", lightHex: "#e6e9f8")
        public static let topicBorder = SemanticColor(id: "mindmap.topic.border", lightHex: "#2a357f")
        public static let topicText = SemanticColor(id: "mindmap.topic.text", lightHex: "#0e1546")
        public static let nodeFill = SemanticColor(id: "mindmap.node.fill", lightHex: "#efeff3")
        public static let nodeBorder = SemanticColor(id: "mindmap.node.border", lightHex: "#8c8c9a")
        public static let nodeText = SemanticColor(id: "mindmap.node.text", lightHex: "#2a2a36")

        public struct NodeTypes: NotationNodeTypes {
            public static var all: [NodeType] { [topic, node] }

            public static var allDefinitions: [NodeTypeDefinition] {
                [
                    NodeTypeDefinition(
                        topic, description: "The starting point of a Mind Map. Note here what the Mind Map is about."),
                    NodeTypeDefinition(
                        node,
                        description:
                            "A branch of the Mind Map: any thought that makes sense to you. It is drawn as a box while other Nodes hang on it, and as plain text while none do."
                    ),
                ]
            }

            public static let topic = NodeType(rawValue: "Topic")
            public static let node = NodeType(rawValue: "Node")
        }

        public struct EdgeTypes: NotationEdgeTypes {
            public static var all: [EdgeType] { [topicToNode, nodeToNode] }

            public static var allDefinitions: [EdgeTypeDefinition] {
                [
                    EdgeTypeDefinition(topicToNode, description: "A major idea of the Topic."),
                    EdgeTypeDefinition(nodeToNode, description: "A thought that belongs to another, usually a detail of it."),
                ]
            }

            public static let topicToNode = EdgeType(id: "topic_to_node", from: NodeTypes.topic, to: NodeTypes.node)
            public static let nodeToNode = EdgeType(id: "node_to_node", from: NodeTypes.node, to: NodeTypes.node)
        }

        static let boxed = NodeStyleLayout.contentNode(fill: nodeFill, border: nodeBorder, textColor: nodeText)

        public static var values: [TypeValues] {
            [
                .preset(
                    NodeTypes.topic, .contentNode(fill: topicFill, border: topicBorder, textColor: topicText), fontsize: 18),
                .preset(NodeTypes.node, boxed),
                .nodeType(NodeTypes.node, [Attributes.Node.totalInDegreeMin(1)]),
                .edgeType(EdgeTypes.topicToNode, [Attributes.Edge.dir(.none)]),
                .edgeType(EdgeTypes.nodeToNode, [Attributes.Edge.dir(.none)]),
                .diagram([Attributes.Group.layoutDirection(.bothSides)]),
            ]
        }

        public static var step: TransformStep? { unboxLeavesStep }

        public static var qualityChecks: [QualityCheck] {
            [
                QualityCheckRegistry.exactlyOneCheck(nodeTypeName: NodeTypes.topic.id, in: "Mind Map"),
                QualityCheckRegistry.treeStructure,
            ]
        }
    }
}

extension Notations.MindMap {
    public static var counterexamples: [Counterexample] {
        [
            Counterexample(
                "noParallelEdges",
                """
                vgraph porto: MindMap "Porto" {
                    node trip: Topic "A week in Porto";
                    node stay: Node "Where to stay";
                    edge trip -> stay: topic_to_node;
                    edge trip -> stay: topic_to_node;
                }
                """),
            Counterexample(
                "exactlyOne",
                """
                vgraph holidays: MindMap "Holidays" {
                    node porto: Topic "A week in Porto";
                    node oslo: Topic "A weekend in Oslo";
                    node stay: Node "Where to stay";
                    node ski: Node "Cross-country skiing";
                    edge porto -> stay: topic_to_node;
                    edge oslo -> ski: topic_to_node;
                }
                """),
            Counterexample(
                "treeStructure",
                """
                vgraph porto: MindMap "Porto" {
                    node trip: Topic "A week in Porto";
                    node see: Node "What to see";
                    node budget: Node "Budget";
                    node boat: Node "Douro valley by boat";
                    edge trip -> see: topic_to_node;
                    edge trip -> budget: topic_to_node;
                    edge see -> boat: node_to_node;
                    edge budget -> boat: node_to_node;
                }
                """),
        ]
    }
}
