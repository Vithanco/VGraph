import Testing

@testable import VGLanguage
@testable import VGraph

private func parse(_ source: String) throws -> VGraph {
    try VGraphParser(logger: NoOpLogger()).parse(source: source)
}

private func crt(_ body: String) throws -> VGraph {
    try parse(
        """
        vgraph t: CRT "T" {
            node a: Changeable "A"; node b: Given "B"; node c: UndesirableEffect "C"; node d: UndesirableEffect "D";
            \(body)
        }
        """)
}

/// Junctors that may lead into each other, which no built-in notation allows.
private let needs = """
    vnotation Needs {
        diagramLogic: necessaryCondition
        node type: Step [nodeStyle: bareText]
        node type: OrJunctor [nodeStyle: iconOnly, icon: "or"]
        edge type: needs from: Step to: Step
        edge type: needsOne from: OrJunctor to: Step
        edge type: option from: Step to: OrJunctor
        edge type: nested from: OrJunctor to: OrJunctor
    }
    """

private func box(_ id: String) -> LogicalOperand { .box(Node(rawValue: id)) }

@Suite("Logical edges")
struct LogicalEdgeTest {

    @Test("An edge between two boxes is a logical edge of its own, so two causes make two")
    func plainEdges() throws {
        let edges = try crt("edge a -> c; edge b -> c;").logicalEdges
        #expect(edges.map { $0.operand } == [box("a"), box("b")])
        #expect(edges.allSatisfy { $0.result == Node(rawValue: "c") })
    }

    @Test("An AND is part of the logical edge that leaves it")
    func anAndJoinsItsInputs() throws {
        let graph = try crt("node j: AndJunctor; edge a -> j; edge b -> j; edge j -> c;")
        let edge = try #require(graph.logicalEdges.first)
        #expect(graph.logicalEdges.count == 1)
        #expect(edge.operand == .all([box("a"), box("b")]))
        #expect(edge.result == Node(rawValue: "c"))
        #expect(graph.get(edge: edge.edge)?.from == Node(rawValue: "j"))
    }

    @Test("An AND with two effects makes two logical edges with the same causes")
    func anAndWithTwoEffects() throws {
        let edges = try crt("node j: AndJunctor; edge a -> j; edge b -> j; edge j -> c; edge j -> d;").logicalEdges
        #expect(edges.map { $0.result.id } == ["c", "d"])
        #expect(edges.allSatisfy { $0.operand == .all([box("a"), box("b")]) })
        #expect(edges[0].edge != edges[1].edge)
    }

    @Test("An OR within an OR stays nested")
    func nestedJunctors() throws {
        let graph = try parse(
            """
            \(needs)
            vgraph c: Needs "C" {
                node need: Step "Need"; node w1: Step "Fast"; node w2: Step "Cheap"; node w3: Step "Good";
                node o1: OrJunctor; node o2: OrJunctor;
                edge o1 -> need; edge w1 -> o1; edge o2 -> o1; edge w2 -> o2; edge w3 -> o2;
            }
            """)
        let edge = try #require(graph.logicalEdges.first)
        #expect(graph.logicalEdges.count == 1)
        #expect(edge.result == Node(rawValue: "need"))
        #expect(edge.operand == .any([box("w1"), .any([box("w2"), box("w3")])]))
        #expect(edge.operand.boxes.map { $0.id } == ["w1", "w2", "w3"])
    }

    @Test("A junctor nothing leads into is left out of the one it leads to")
    func emptyNestedJunctor() throws {
        let graph = try parse(
            """
            \(needs)
            vgraph c: Needs "C" {
                node need: Step "Need"; node w: Step "Fast"; node o1: OrJunctor; node o2: OrJunctor;
                edge o1 -> need; edge w -> o1; edge o2 -> o1;
            }
            """)
        #expect(graph.logicalEdges.map { $0.operand } == [.any([box("w")])])
    }

    @Test("Junctors in a ring do not go round for ever")
    func junctorsInARing() throws {
        let graph = try parse(
            """
            \(needs)
            vgraph c: Needs "C" {
                node need: Step "Need"; node w: Step "Fast"; node o1: OrJunctor; node o2: OrJunctor;
                edge o1 -> need; edge o2 -> o1; edge o1 -> o2; edge w -> o2;
            }
            """)
        #expect(graph.logicalEdges.map { $0.operand } == [.any([.any([box("w")])])])
    }

    @Test("A Concept Map Relation joins nothing: each of its edges stays its own")
    func aRelationIsNoJunctor() throws {
        let graph = try parse(
            """
            vgraph m: ConceptMap "M" {
                node s: Concept "Skill"; node p: Concept "Prompt"; node r: Relation "carries"; node m: Concept "Method";
                edge s -> r; edge p -> r; edge r -> m;
            }
            """)
        #expect(graph.logicalEdges.count == 3)
    }
}

@Suite("Attributes of a logical edge")
struct LogicalEdgeAttributeTest {

    private let body = "node j: AndJunctor; edge a -> j; edge b -> j; edge j -> c; edge j -> d;"

    @Test("A value set on a logical edge is read back from it, and only from it")
    func setAndGet() throws {
        let graph = try crt(body)
        let toC = try #require(graph.logicalEdges.first)
        let written = try graph.setting(logicalEdge: toC, attribute: Attributes.Edge.url("https://example.org"))

        #expect(try written.get(logicalEdge: toC, attribute: Attributes.Edge.url) == "https://example.org")
        let toD = try #require(written.logicalEdges.last)
        #expect(try written.get(logicalEdge: toD, attribute: Attributes.Edge.url) == "")
    }

    @Test("It survives writing the document and reading it again")
    func roundTrip() throws {
        let graph = try crt(body)
        let written = try graph.setting(
            logicalEdge: try #require(graph.logicalEdges.first), attribute: Attributes.Edge.url("https://example.org"))
        let again = try parse(try VGLExporter().export(graph: written))

        #expect(
            try again.logicalEdges.map { try again.get(logicalEdge: $0, attribute: Attributes.Edge.url) }
                == ["https://example.org", ""])
    }

    @Test("It takes edge attributes only")
    func refusesANodeAttribute() throws {
        let graph = try crt(body)
        let edge = try #require(graph.logicalEdges.first)
        #expect(throws: VError.wrongTarget(is: .node, insteadOf: .edge)) {
            try graph.setting(logicalEdge: edge, attribute: Attributes.Node.description("no"))
        }
    }

    @Test("Moving a cause keeps what was set, since the edge that holds it stays")
    func survivesMovingACause() throws {
        let graph = try crt(body)
        let edge = try #require(graph.logicalEdges.first)
        let written = try graph.setting(logicalEdge: edge, attribute: Attributes.Edge.url("https://example.org"))
        let intoAnd = try #require(written.edges.first { $0.from.id == "b" })
        let moved = try written.reattachingAndRetyping(edge: intoAnd.id, from: Node(rawValue: "d"))

        let after = try #require(moved.logicalEdges.first)
        #expect(after.operand == .all([box("a"), box("d")]))
        #expect(try moved.get(logicalEdge: after, attribute: Attributes.Edge.url) == "https://example.org")
    }
}

@Suite("Inserting a node into an edge that holds something")
struct InsertingIntoALogicalEdgeTest {

    private func inserting(_ type: String, into graph: VGraph) throws -> VGraph {
        let edge = try #require(graph.edges.first)
        let candidate = try #require(graph.splitCandidates(for: edge.id).first { $0.nodeType.id == type })
        return try graph.splitting(edge.id, into: candidate.nodeType, incoming: candidate.incoming, outgoing: candidate.outgoing).0
    }

    private func set(_ graph: VGraph) throws -> [String] {
        try graph.logicalEdges.map { "\($0.result.id): \(try graph.get(logicalEdge: $0, attribute: Attributes.Edge.url))" }
    }

    @Test("An AND leaves it on the logical edge")
    func anAnd() throws {
        #expect(try set(try inserting("AndJunctor", into: try crt("edge a -> c [url: \"x\"];"))) == ["c: x"])
    }

    @Test("A box makes two logical edges, and the first drawn keeps it")
    func aBox() throws {
        let graph = try inserting("IntermediateEffect", into: try crt("edge a -> c [url: \"x\"];"))
        #expect(Set(try set(graph)) == ["intermediateeffect_1: x", "c: "])
    }
}

@Suite("Junctors in a vnotation")
struct JunctorDeclarationTest {

    private func plan(joinedBy type: String) throws -> VGraph {
        try parse(
            """
            vnotation Plan {
                diagramLogic: necessaryCondition
                node type: Step [nodeStyle: bareText]
                node type: \(type) [nodeStyle: iconOnly, icon: "or"]
                edge type: joined from: Step to: \(type)
                edge type: leads from: \(type) to: Step
            }
            vgraph p: Plan "P" {
                node goal: Step "Goal"; node x: Step "X"; node y: Step "Y"; node j: \(type);
                edge j -> goal; edge x -> j; edge y -> j;
            }
            """)
    }

    @Test("A type is a junctor by its name, in either spelling", arguments: ["AndJunctor", "AND", "OrJunctor", "OR"])
    func byName(type: String) throws {
        let both = [box("x"), box("y")]
        #expect(try plan(joinedBy: type).logicalEdges.map { $0.operand } == [type.hasPrefix("A") ? .all(both) : .any(both)])
    }

    @Test("Any other name makes a box, so each edge stays its own")
    func anyOtherName() throws {
        #expect(try plan(joinedBy: "Either").logicalEdges.count == 3)
    }

    @Test("Only the junctor the logic already implies is redundant")
    func redundant() throws {
        #expect(GenericQualityChecks.redundantJunctor(graph: try plan(joinedBy: "AndJunctor")).count == 1)
        #expect(GenericQualityChecks.redundantJunctor(graph: try plan(joinedBy: "OrJunctor")).isEmpty)
    }
}
