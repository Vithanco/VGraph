public enum ReviewSubject: Hashable, Sendable {
    case box(Node)
    case logicalEdge(LogicalEdge)

    var key: ItemKey {
        switch self {
        case .box(let node): return ItemKey(node)
        case .logicalEdge(let logicalEdge): return ItemKey(logicalEdge.edge)
        }
    }
}

public enum ReviewState: Hashable, Sendable {
    case never
    case outdated
    case current
}

/// Where the review of a diagram stands, read from the diagram and never stored (ADR-0044).
public struct Review: Sendable {
    public struct Item: Sendable {
        public let subject: ReviewSubject
        public let name: String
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

    /// Nil in a notation whose logical edges have no sentence yet (Vithanco/VGraph#170).
    public init?(of graph: VGraph) {
        guard let (boxes, logicalEdges) = Self.boxesAndLogicalEdges(of: graph) else { return nil }
        let spoken = logicalEdges.compactMap { edge in graph.sentence(of: edge).map { (edge: edge, sentence: $0) } }
        let causes = Dictionary(grouping: logicalEdges) { $0.result }

        title = (try? graph.get(attribute: Attributes.Group.label)) ?? ""
        items =
            boxes.map { box in
                Item(
                    subject: .box(box), name: graph.clause(box),
                    reservations: Self.reservations(ReservationCategory.ofBoxes) { try? graph.get(node: box, attribute: $0) },
                    lastReviewed: (try? graph.get(node: box, attribute: Attributes.Node.reviewed)) ?? .never,
                    today: ReviewedWording(of: box, causes: causes[box] ?? [], in: graph))
            }
            + spoken.map { edge, sentence in
                Item(
                    subject: .logicalEdge(edge), name: sentence,
                    reservations: Self.reservations(ReservationCategory.ofLogicalEdges) { try? graph.get(logicalEdge: edge, attribute: $0) },
                    lastReviewed: (try? graph.get(logicalEdge: edge, attribute: Attributes.Edge.reviewed)) ?? .never,
                    today: ReviewedWording(of: edge, in: graph))
            }
    }

    /// For the quality check on misplaced reservations, which needs none of them read.
    static func subjects(of graph: VGraph) -> [ReviewSubject]? {
        boxesAndLogicalEdges(of: graph).map { boxes, logicalEdges in
            boxes.map { .box($0) } + logicalEdges.map { .logicalEdge($0) }
        }
    }

    private static func boxesAndLogicalEdges(of graph: VGraph) -> ([Node], [LogicalEdge])? {
        guard Notations.compiledEntry(of: graph)?.sentenceForm != nil else { return nil }
        let boxes = graph.inDeclarationOrder(graph.nodes).filter { !graph.isJunctor($0) && !graph.isAnnotation($0) }
        return (boxes, graph.logicalEdges.filter { graph.canBeSpoken($0) })
    }

    private static func reservations(
        _ categories: [ReservationCategory], read: (TypedAttributeDefinition<Reservation>) -> Reservation?
    ) -> [(category: String, hunches: [Hunch])] {
        categories.compactMap { category in
            let hunches = read(category.attribute)?.hunches ?? []
            return hunches.isEmpty ? nil : (category.name, hunches)
        }
    }
}

extension Review {
    public var markdown: String {
        let open = section("Still open", holding: [.open])
        let accepted = section("Accepted, not fixed yet", holding: [.accepted])
        let settled = section("Settled", holding: [.answered, .dismissed])
        let sections = [open, accepted, outdated, neverReviewed, settled].compactMap { $0 }
        return (["# Review: \(Self.escaped(title))", summary] + sections).joined(separator: "\n\n") + "\n"
    }

    private var summary: String {
        let hunches = items.flatMap { $0.reservations.flatMap { $0.hunches } }
        let count = { (state: HunchState) in hunches.filter { $0.state == state }.count }
        return "Reviewed as they are now: \(items.filter { $0.state == .current }.count) of \(items.count) boxes and logical edges. "
            + "Open hunches: \(count(.open)). Accepted but not fixed yet: \(count(.accepted))."
    }

    private func section(_ title: String, holding states: Set<HunchState>) -> String? {
        let found = items.compactMap { item -> String? in
            let reservations = item.reservations.compactMap { category, hunches -> String? in
                let lines = hunches.filter { states.contains($0.state) }.map { "  - \(Self.line(for: $0))" }
                return lines.isEmpty ? nil : "- \(category)\n\(lines.joined(separator: "\n"))"
            }
            return reservations.isEmpty ? nil : "**\(Self.escaped(item.name))**\n\n\(reservations.joined(separator: "\n"))"
        }
        return found.isEmpty ? nil : "## \(title)\n\n\(found.joined(separator: "\n\n"))"
    }

    private var outdated: String? {
        let found = items.filter { $0.state == .outdated }.map { item in
            "- **\(Self.escaped(item.name))**\n"
                + "  - reviewed as: \(Self.escaped(item.lastReviewed.asString))\n"
                + "  - now: \(Self.escaped(item.today.asString))"
        }
        return found.isEmpty ? nil : "## Needs another look\n\n\(found.joined(separator: "\n"))"
    }

    private var neverReviewed: String? {
        let found = items.filter { $0.state == .never }.map { "- \(Self.escaped($0.name))" }
        return found.isEmpty ? nil : "## Not reviewed yet\n\n\(found.joined(separator: "\n"))"
    }

    private static func line(for hunch: Hunch) -> String {
        let text = hunch.text.map { "\(hunch.state.value): \(escaped($0))" } ?? "\(hunch.state.value), without saying what"
        return text + (hunch.answer.map { " — because: \(escaped($0))" } ?? "")
    }

    /// An author's text is not Markdown, and a line break would end its list item.
    private static func escaped(_ text: String) -> String {
        text.reduce(into: "") { result, character in
            if character.isNewline {
                result.append(" ")
            } else {
                if "\\*_`<[#".contains(character) { result.append("\\") }
                result.append(character)
            }
        }
    }
}
