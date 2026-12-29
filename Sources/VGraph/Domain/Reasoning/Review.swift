public enum ReviewState: Hashable, Sendable {
    case never
    case outdated
    case current
}

/// Never stored (ADR-0044).
public struct Review: Sendable {
    public struct Item: Sendable {
        public let name: String
        let target: QualityTarget
        public let reservations: [(category: String, hunches: [Hunch])]
        public let lastReviewed: ReviewedWording
        public let today: ReviewedWording

        public var state: ReviewState {
            guard lastReviewed != .never else { return .never }
            return lastReviewed.saysTheSame(as: today) ? .current : .outdated
        }
    }

    public let title: String
    public let items: [Item]

    public init?(of graph: VGraph) {
        guard let (boxes, logicalEdges) = Self.boxesAndLogicalEdges(of: graph) else { return nil }
        let spoken = logicalEdges.compactMap { edge in graph.sentence(of: edge).map { (edge: edge, sentence: $0) } }
        let causes = Dictionary(grouping: logicalEdges) { $0.result }

        title = (try? graph.get(attribute: Attributes.Group.label)) ?? ""
        items =
            boxes.map { box in
                Item(
                    name: graph.clause(box),
                    target: .node(box.id),
                    reservations: Self.reservations(ReservationCategory.ofBoxes) { try? graph.get(node: box, attribute: $0) },
                    lastReviewed: (try? graph.get(node: box, attribute: Attributes.Node.reviewed)) ?? .never,
                    today: ReviewedWording(of: box, causes: causes[box] ?? [], in: graph))
            }
            + spoken.map { edge, sentence in
                Item(
                    name: sentence,
                    target: graph.get(edge: edge.edge).map { .edge($0) } ?? .graph,
                    reservations: Self.reservations(ReservationCategory.ofLogicalEdges) { try? graph.get(logicalEdge: edge, attribute: $0) },
                    lastReviewed: (try? graph.get(logicalEdge: edge, attribute: Attributes.Edge.reviewed)) ?? .never,
                    today: ReviewedWording(of: edge, in: graph))
            }
    }

    static func reviewable(in graph: VGraph) -> Set<ItemKey>? {
        boxesAndLogicalEdges(of: graph).map { boxes, logicalEdges in
            Set(boxes.map { ItemKey($0) } + logicalEdges.map { ItemKey($0.edge) })
        }
    }

    private static func boxesAndLogicalEdges(of graph: VGraph) -> ([Node], [LogicalEdge])? {
        guard Notations.compiledEntry(of: graph)?.sentenceForm != nil else { return nil }
        let boxes = graph.inDeclarationOrder(graph.nodes).filter { !graph.isJunctor($0) && !graph.isAnnotation($0) }
        return (boxes, graph.logicalEdges.filter { graph.canBeSpoken($0) })
    }

    private static func reservations(
        _ categories: [TypedAttributeDefinition<Reservation>], read: (TypedAttributeDefinition<Reservation>) -> Reservation?
    ) -> [(category: String, hunches: [Hunch])] {
        categories.compactMap { category in
            let hunches = read(category)?.hunches ?? []
            return hunches.isEmpty ? nil : (category.name, hunches)
        }
    }
}
