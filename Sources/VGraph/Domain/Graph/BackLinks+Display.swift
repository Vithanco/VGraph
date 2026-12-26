// What a back link does to the view graph (ADR-0042). Like loop markers, back
// links are found on the model and only then projected onto what is drawn
// (ADR-0027): a fold must neither hide a loop's closing nor make one up.

extension TransformStep.Id {
    public static var recordBackLinks: Self { "recordBackLinks" }
    public static var paintBackLinks: Self { "paintBackLinks" }
}

extension Attributes.Edge {
    public static let backLink = TypedAttributeDefinition<Bool>(
        id: "edge.backLink",
        name: "backLink",
        description: "Draw this link as the one that closes its loop, against the diagram's direction",
        defaultValue: false,
        target: .edge
    )

    public static let backLinkNumber = TypedAttributeDefinition<Int>(
        id: "edge.backLinkNumber",
        name: "Back Link Number",
        description: "The number of the back link this edge is drawn as, 0 for none. Runtime-only.",
        defaultValue: 0,
        target: .edge
    )

    public static let loopNumbers = TypedAttributeDefinition<[Int]>(
        id: "edge.loopNumbers",
        name: "Loop Numbers",
        description: "The back links whose loops run along this edge, set but empty where every loop closes at several. Runtime-only.",
        defaultValue: [],
        target: .edge
    )
}

extension Attributes.Group {
    public static let loopNotes = TypedAttributeDefinition<[String]>(
        id: "graph.loopNotes",
        name: "Loop Notes",
        description: "What the loops closing at each back link are, in the order of their numbers. Runtime-only.",
        defaultValue: [],
        target: .group
    )
}

extension VGraph {
    public var drawsBackLinks: Bool {
        Notations.compiledEntry(of: self)?.step?.id == .recordBackLinks
    }

    public func backLinkNumber(of edge: Edge.Id) -> Int? {
        let number = (try? get(edge: edge, attribute: Attributes.Edge.backLinkNumber)) ?? 0
        return number > 0 ? number : nil
    }

    public func isBackLink(_ edge: Edge.Id) -> Bool { backLinkNumber(of: edge) != nil }

    public func loopNumbers(of edge: Edge.Id) -> [Int] {
        (try? get(edge: edge, attribute: Attributes.Edge.loopNumbers)) ?? []
    }

    /// The edges on the loops that close at each back link, by its number.
    public var edgesByLoop: [Int: [Edge]] {
        edges.reduce(into: [:]) { result, edge in
            for number in loopNumbers(of: edge.id) { result[number, default: []].append(edge) }
        }
    }

    /// None where the notation has nothing to say about the loops.
    public func loopNote(of number: Int) -> String? {
        let notes = (try? get(attribute: Attributes.Group.loopNotes)) ?? []
        return notes.indices.contains(number - 1) && !notes[number - 1].isEmpty ? notes[number - 1] : nil
    }

    private func isOnLoop(_ edge: Edge.Id) -> Bool {
        ownValues(of: ItemKey(edge))[Attributes.Edge.loopNumbers.id] != nil
    }

    private func isChosen(_ edge: Edge.Id) -> Bool {
        (try? get(edge: edge, attribute: Attributes.Edge.backLink)) ?? false
    }

    private var chosenBackLinks: [Edge] { edges.filter { isChosen($0.id) } }

    private func recording(_ edge: Edge.Id, backLink number: Int?, loops: [Int]) throws(VError) -> VGraph {
        try setting(edge: edge, attribute: Attributes.Edge.backLinkNumber(number ?? 0))
            .setting(edge: edge, attribute: Attributes.Edge.loopNumbers(loops))
    }

    /// `describing` says what the loops recorded in a graph are, in the order of their numbers.
    static func recordBackLinksStep(
        leadingTo effects: [NodeType], describing: ((VGraph) -> [String])? = nil
    ) -> TransformStep {
        TransformStep(.recordBackLinks, recordsStructure: true) { (graph: VGraph) throws(VError) in
            if graph.completedSteps.contains(.recordBackLinks) { return graph }
            let links = LoopLinks(of: graph)
            guard links.haveLoop else { return graph }
            let found = BackLinks(
                among: links, choices: graph.chosenBackLinks, effects: effects.flatMap { graph.nodes(ofType: $0) })
            let recorded = try graph.edges.folding(graph) { (result, edge) throws(VError) in
                guard found.isOnLoop(from: edge.from, to: edge.to) else { return result }
                return try result.recording(
                    edge.id, backLink: found.number(from: edge.from, to: edge.to),
                    loops: found.loops(from: edge.from, to: edge.to))
            }
            guard let describing else { return recorded }
            return try recorded.setting(graphAttribute: Attributes.Group.loopNotes(describing(recorded)))
        }
    }

    /// `recorded` still holds what the view hides.
    func recordingBackLinksOnDerivedEdges(from recorded: VGraph, visible: Set<String>) throws(VError) -> VGraph {
        let derived = edges.filter { isDerived($0.id) }
        let backLinks = recorded.edges.filter { recorded.isBackLink($0.id) }
        guard !derived.isEmpty, !backLinks.isEmpty else { return self }
        let found = BackLinks(among: LoopLinks(of: recorded), choices: backLinks, effects: [])
        let hidden = Set(recorded.nodes.filter { !visible.contains($0.id) })
        return try derived.folding(self) { (result, edge) throws(VError) in
            guard found.isOnLoop(from: edge.from, to: edge.to) else { return result }
            let number = found.number(from: edge.from, through: hidden, to: edge.to)
            return try result.recording(
                edge.id, backLink: number, loops: number.map { [$0] } ?? found.loops(from: edge.from, to: edge.to))
        }
    }

    func recordingBackLink(on bundle: Edge.Id, standingFor members: [Edge], in original: VGraph) throws(VError) -> VGraph {
        let onLoop = members.filter { original.isOnLoop($0.id) }
        guard !onLoop.isEmpty else { return self }
        return try recording(
            bundle, backLink: onLoop.compactMap { original.backLinkNumber(of: $0.id) }.min(),
            loops: onLoop.flatMap { original.loopNumbers(of: $0.id) }.uniqued().sorted())
    }

    /// Runs once folding has settled which edges are drawn, so that a value found
    /// on an edge is the author's. That one stays: it marks a meaning.
    static var paintBackLinksStep: TransformStep {
        TransformStep(.paintBackLinks) { (graph: VGraph) throws(VError) in
            guard graph.completedSteps.contains(.recordBackLinks) else { return graph }
            return try graph.edges.filter { graph.isOnLoop($0.id) }.folding(graph) { (result, edge) throws(VError) in
                let own = graph.ownValues(of: ItemKey(edge.id))
                return try graph.loopLook(of: edge.id).filter { own[$0.id] == nil }
                    .folding(result) { (result, attribute) throws(VError) in
                        try result.setting(edge: edge.id, attribute: attribute)
                    }
            }
        }
    }

    private func loopLook(of edge: Edge.Id) -> [Attribute] {
        if isBackLink(edge) {
            return [Attributes.Edge.color(SemanticColor.backLink.resolve(darkMode: false)), Attributes.Edge.penwidth(3)]
                + (isDerived(edge) ? [] : [Attributes.Edge.style(.dashed)])
        }
        guard loopMarkers != .none else { return [] }
        return [Attributes.Edge.color(SemanticColor.loopTint.resolve(darkMode: false)), Attributes.Edge.penwidth(2)]
    }
}

extension VGraph {
    private func reading(view: String?) throws(VError) -> VGraph {
        guard let view else { return self }
        return VGraph(base: self, readLayer: try viewLayer(view))
    }

    public func canBeBackLink(_ edge: Edge.Id) -> Bool {
        guard drawsBackLinks, let edge = get(edge: edge) else { return false }
        return LoopLinks(of: self).closesLoop(edge)
    }

    public func isChosenBackLink(_ edge: Edge.Id, inView view: String?) -> Bool {
        drawsBackLinks && ((try? reading(view: view))?.isChosen(edge) ?? false)
    }

    public func choosingBackLink(_ id: Edge.Id, inView view: String?) throws(VError) -> VGraph {
        guard let edge = get(edge: id), canBeBackLink(id) else {
            throw VError.commandUnavailable(.toggleBackLink, target: id.id)
        }
        let earlier = try reading(view: view).chosenBackLinks.filter { $0.id != id }
        let needed = LoopLinks(of: self).needed(among: earlier, given: edge)
        let cleared = try earlier.filter { !needed.contains($0.id) }.folding(self) { (result, other) throws(VError) in
            try result.settingBackLink(other.id, to: false, inView: view)
        }
        return try cleared.settingBackLink(id, to: true, inView: view)
    }

    public func forgettingBackLink(_ id: Edge.Id, inView view: String?) throws(VError) -> VGraph {
        guard isChosenBackLink(id, inView: view) else {
            throw VError.commandUnavailable(.toggleBackLink, target: id.id)
        }
        return try settingBackLink(id, to: false, inView: view)
    }

    private func settingBackLink(_ edge: Edge.Id, to chosen: Bool, inView view: String?) throws(VError) -> VGraph {
        let attribute = Attributes.Edge.backLink(chosen)
        guard let view else { return try setting(edge: edge, attribute: attribute) }
        return try settingInView(view, attribute, for: ItemKey(edge))
    }
}
