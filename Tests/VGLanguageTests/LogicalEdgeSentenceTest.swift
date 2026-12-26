// The sentence is what a person is asked to agree with, so its wording is the contract.

import Testing

@testable import VGLanguage
@testable import VGraph

private func parse(_ source: String) throws -> VGraph {
    try VGraphParser(logger: NoOpLogger()).parse(source: source)
}

private func sentences(_ graph: VGraph) -> [String] { graph.logicalEdges.compactMap { graph.sentence(of: $0) } }

@Suite("Logical edges read aloud")
struct LogicalEdgeSentenceTest {

    @Test("Causes joined by an AND make one sentence, separate causes one each", arguments: ["CRT", "FRT", "TRT"])
    func perNotation(notation: String) throws {
        let graph = try parse(
            """
            vgraph t: \(notation) "T" {
                node hours: IntermediateEffect "I work long hours."; node rest: Given "I need rest";
                node sleep: Changeable "I sleep badly"; node tired: UndesirableEffect "I am exhausted.";
                node j: AndJunctor;
                edge hours -> j; edge rest -> j; edge j -> tired; edge sleep -> tired;
            }
            """)
        #expect(
            Set(sentences(graph)) == [
                #"If "I work long hours" and "I need rest", then "I am exhausted"."#,
                #"If "I sleep badly", then "I am exhausted"."#,
            ])
    }

    @Test("A vnotation extending one of them reads the same way")
    func extending() throws {
        let graph = try parse(
            """
            vnotation Mine extends CRT { node type: Extra [nodeStyle: bareText] }
            vgraph t: Mine "T" { node a: Changeable "A"; node b: UndesirableEffect "B"; edge a -> b; }
            """)
        #expect(sentences(graph) == [#"If "A", then "B"."#])
    }

    @Test("Quotes within a text become single, so each text still ends where it should")
    func quotesWithin() throws {
        let graph = try parse(#"vgraph t: CRT "T" { node a: Changeable "I say \"yes\""; node b: UndesirableEffect "B"; edge a -> b; }"#)
        #expect(sentences(graph) == [#"If "I say 'yes'", then "B"."#])
    }

    @Test("An AND nothing leads into says nothing")
    func noCauses() throws {
        let graph = try parse(#"vgraph t: CRT "T" { node j: AndJunctor; node b: UndesirableEffect "B"; edge j -> b; }"#)
        #expect(sentences(graph).isEmpty)
    }

    /// The other notations need their own wording first (Vithanco/VGraph#170), and in an ADTree a
    /// Defense counters an Attack rather than causing it.
    @Test("No other notation is read as if … then", arguments: ["ADTree", "EC", "PRT", "GoalTree", "BBS", "IBIS", "ConceptMap"])
    func otherNotations(notation: String) throws {
        let entry = try #require(NotationRegistry.entry(for: notation))
        #expect(entry.sentenceForm == nil)
    }
}

@Suite("Mistakes of form in the cause-and-effect trees")
struct FormCheckTest {

    private func findings(_ check: String, _ body: String) throws -> [QualityTarget] {
        let graph = try parse("vgraph t: CRT \"T\" {\n\(body)\n}")
        return try QualityCheckRegistry.resolve(QualityCheckSpec(name: check))(graph).map { $0.target }
    }

    @Test("A junctor with one input joins nothing")
    func junctorsJoinSeveral() throws {
        let boxes = #"node a: Changeable "A"; node g: Given "G"; node b: UndesirableEffect "B"; node j: AndJunctor;"#
        #expect(try findings("junctorsJoinSeveral", boxes + "edge a -> j; edge j -> b;") == [.node("j")])
        #expect(try findings("junctorsJoinSeveral", boxes + "edge a -> j; edge g -> j; edge j -> b;").isEmpty)
    }

    @Test("A box showing only its id is reported, a junctor needs no text")
    func nodesHaveText() throws {
        let source = #"node a: Changeable ""; node g: Given; node b: UndesirableEffect "B"; node j: AndJunctor "";"#
        #expect(Set(try findings("nodesHaveText", source)) == [.node("a"), .node("g")])
    }

    @Test("The second box with a text is reported, a different text is not")
    func noRepeatedText() throws {
        #expect(
            try findings(
                "noRepeatedText",
                #"node a: Changeable "Same "; node b: UndesirableEffect "Same"; node c: Given "same"; node j: AndJunctor ""; node k: AndJunctor "";"#)
                == [.node("b")])
    }

    @Test("The cause-and-effect trees run all three", arguments: ["CRT", "FRT", "TRT"])
    func adopters(notation: String) throws {
        let entry = try #require(NotationRegistry.entry(for: notation))
        #expect(entry.namedQualityChecks.map { $0.name } == ["noParallelEdges", "junctorsJoinSeveral", "nodesHaveText", "noRepeatedText"])
    }
}
