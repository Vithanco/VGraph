// What a review reads from a diagram (ADR-0044): its reservations, what has changed
// since they were looked at, and the Markdown a person reads.

import Testing

@testable import VGLanguage
@testable import VGraph

private func parse(_ source: String) throws -> VGraph {
    try VGraphParser(logger: NoOpLogger()).parse(source: source)
}

private func item(_ name: String, in graph: VGraph) throws -> Review.Item {
    let review = try #require(Review(of: graph))
    return try #require(review.items.first { $0.name == name })
}

/// A CRT has no OR of its own.
private let either = "vnotation Tree extends CRT { node type: OrJunctor [nodeStyle: bareText, connective: or] }"

/// `hours` AND `rest` lead to `tired`; so does `sleep` alone.
private func tree(
    hours: String = "I work long hours", junctor: String = "AndJunctor", sleep: Bool = true, tiredHas: String = "", edgeHas: String = ""
) -> String {
    """
    \(either)
    vgraph t: Tree "My tree" {
        node hours: Changeable "\(hours)"; node rest: Given "I need rest"; node sleep: Changeable "I sleep badly";
        node tired: UndesirableEffect "I am exhausted"\(tiredHas);
        node j: \(junctor);
        edge hours -> j; edge rest -> j; edge j -> tired\(edgeHas);
        \(sleep ? "edge sleep -> tired;" : "")
    }
    """
}

private let sentence = #"If "I work long hours" and "I need rest", then "I am exhausted"."#
private let reviewedEdge = #" [reviewed: (if "I work long hours" and "I need rest", then "I am exhausted")]"#
private let reviewedBox = #" [reviewed: ("I am exhausted", from "I work long hours" and "I need rest", from "I sleep badly")]"#

@Suite("Review")
struct ReviewTest {

    @Test("A review covers every box and logical edge, and no junctor or annotation")
    func items() throws {
        let graph = try parse(
            """
            vgraph t: CRT, Annotation "T" {
                node a: Changeable "A"; node b: Changeable "B"; node c: UndesirableEffect "C"; node j: AndJunctor;
                node n: Annotation "a note";
                edge a -> j; edge b -> j; edge j -> c; edge c -> n;
            }
            """)
        #expect(try #require(Review(of: graph)).items.map { $0.name } == [#""A""#, #""B""#, #""C""#, #"If "A" and "B", then "C"."#])
    }

    @Test("Hunches keep their state, text and answer")
    func reservations() throws {
        let graph = try parse(
            tree(edgeHas: #" [causeSufficiency: (accepted "Too much", open, dismissed "Interruptions" because "Hardly any")]"#))
        let found = try item(sentence, in: graph).reservations
        #expect(found.map { $0.category } == ["Cause Sufficiency"])
        #expect(
            found.first?.hunches == [
                Hunch(.accepted, "Too much"), Hunch(.open), Hunch(.dismissed, "Interruptions", because: "Hardly any"),
            ])
    }

    @Test("Reviewed as it is now, whatever the order of the causes or a full stop")
    func current() throws {
        let otherOrder = #" [reviewed: (if "I need rest." and "I work long hours", then "I am exhausted")]"#
        for written in [reviewedEdge, otherOrder] {
            #expect(try item(sentence, in: parse(tree(edgeHas: written))).state == .current)
        }
        let boxInOtherOrder = #" [reviewed: ("I am exhausted", from "I sleep badly", from "I need rest" and "I work long hours")]"#
        for written in [reviewedBox, boxInOtherOrder] {
            #expect(try item(#""I am exhausted""#, in: parse(tree(tiredHas: written))).state == .current)
        }
    }

    @Test("A changed cause or an AND turned into an OR needs another look")
    func outdatedEdge() throws {
        let reworded = try parse(tree(hours: "I work at night", edgeHas: reviewedEdge))
        #expect(try item(#"If "I work at night" and "I need rest", then "I am exhausted"."#, in: reworded).state == .outdated)
        let either = try parse(tree(junctor: "OrJunctor", edgeHas: reviewedEdge))
        #expect(try item(#"If "I work long hours" or "I need rest", then "I am exhausted"."#, in: either).state == .outdated)
    }

    @Test("A box needs another look when a cause goes, though its own text is the same")
    func outdatedBox() throws {
        #expect(try item(#""I am exhausted""#, in: parse(tree(sleep: false, tiredHas: reviewedBox))).state == .outdated)
    }

    @Test("Without reviewed, nobody has looked yet")
    func never() throws {
        #expect(try item(sentence, in: parse(tree())).state == .never)
    }

    @Test("An AND within an OR is told apart from the reverse")
    func nested() throws {
        let source = { (inner: String, outer: String, reviewed: String) in
            """
            \(either)
            vgraph t: Tree "T" {
                node a: Changeable "A"; node b: Changeable "B"; node c: Changeable "C"; node d: UndesirableEffect "D";
                node i: \(inner); node o: \(outer);
                edge a -> i; edge b -> i; edge i -> o; edge c -> o; edge o -> d [reviewed: (if \(reviewed), then "D")];
            }
            """
        }
        let state = { (graph: VGraph) in try #require(Review(of: graph)).items.last?.state }
        #expect(try state(parse(source("AndJunctor", "OrJunctor", #""C" or ("B" and "A")"#))) == .current)
        #expect(try state(parse(source("OrJunctor", "AndJunctor", #""C" or ("B" and "A")"#))) == .outdated)
    }

    @Test("The report says what is open, accepted, changed, not looked at and settled")
    func report() throws {
        let graph = try parse(
            tree(
                sleep: false, tiredHas: reviewedBox,
                edgeHas: #" [causeSufficiency: (accepted "Too *much*", open "The wrong things", dismissed "Interruptions" because "Hardly any")]"#))
        let expected = #"""
            # Review: My tree

            Reviewed as they are now: 0 of 5 boxes and logical edges. Open hunches: 1. Accepted but not fixed yet: 1.

            ## Still open

            **If "I work long hours" and "I need rest", then "I am exhausted".**

            - Cause Sufficiency
              - open: The wrong things

            ## Accepted, not fixed yet

            **If "I work long hours" and "I need rest", then "I am exhausted".**

            - Cause Sufficiency
              - accepted: Too \*much\*

            ## Needs another look

            - **"I am exhausted"**
              - reviewed as: ("I am exhausted", from "I work long hours" and "I need rest", from "I sleep badly")
              - now: ("I am exhausted", from "I work long hours" and "I need rest")

            ## Not reviewed yet

            - "I work long hours"
            - "I need rest"
            - "I sleep badly"
            - If "I work long hours" and "I need rest", then "I am exhausted".

            ## Settled

            **If "I work long hours" and "I need rest", then "I am exhausted".**

            - Cause Sufficiency
              - dismissed: Interruptions — because: Hardly any

            """#
        #expect(Review(of: graph)?.markdown == expected)
    }

    @Test("Three notations can be reviewed, the others not yet")
    func notations() throws {
        for notation in ["CRT", "FRT", "TRT"] { #expect(Review(of: try parse(#"vgraph t: \#(notation) "T" {}"#)) != nil) }
        for notation in ["EC", "PRT", "IBIS", "ADTree"] { #expect(Review(of: try parse(#"vgraph t: \#(notation) "T" {}"#)) == nil) }
    }

    @Test("Reservations where no review reads them are reported")
    func misplaced() throws {
        let messages = { (source: String) in
            Notations.analyzeQuality(graph: try parse(source)).model.map { $0.message }.filter { $0.contains(", but ") && $0.contains(" has ") }
        }
        #expect(try messages(tree(tiredHas: reviewedBox, edgeHas: reviewedEdge)).isEmpty)
        let intoJunctor = try messages(
            #"vgraph t: CRT "T" { node a: Changeable "A"; node j: AndJunctor [clarity: (open "x")]; edge a -> j [tautology: (open "x")]; }"#)
        #expect(intoJunctor.count == 2)
        #expect(intoJunctor.contains { $0.contains("tautology, but only the edge that ends at the result can hold it") })
        #expect(intoJunctor.contains { $0.contains("clarity, but only a box can hold it") })
        let elsewhere = try messages(#"vgraph t: IBIS "T" { node q: Question "Q?" [clarity: (open "x")]; }"#)
        #expect(elsewhere.count == 1 && elsewhere[0].contains("clarity, but this notation has no reviews yet"))
    }

    @Test("An AND inserted into an edge keeps its reservations at the result")
    func splitting() throws {
        let graph = try parse(#"vgraph t: CRT "T" { node a: Changeable "A"; node b: UndesirableEffect "B"; edge a -> b [tautology: (open "x")]; }"#)
        let edge = try #require(graph.edges.first)
        let (split, _) = try graph.splitting(edge.id, into: NodeType(rawValue: "AndJunctor"), incoming: nil, outgoing: nil)
        #expect(try item(#"If "A", then "B"."#, in: split).reservations.first?.hunches == [Hunch(.open, "x")])
    }

    @Test("A view cannot set a reservation")
    func views() {
        #expect(throws: (any Error).self) {
            try parse(#"vgraph t: CRT "T" { node a: Changeable "A"; } vview v { node a [clarity: "(open)"] }"#)
        }
    }
}
