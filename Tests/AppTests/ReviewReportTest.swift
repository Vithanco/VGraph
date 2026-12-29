import Testing

@testable import App
@testable import VGraph

private let tree = """
    vgraph t: CRT "Late" {
        node far: Given "Far away"; node a: Changeable "Nobody plans" [clarity: (open "Who?")];
        node b: Given "Work is hard"; node other: Changeable "People are ill"; node j: AndJunctor;
        node late: UndesirableEffect "We are late"; node angry: UndesirableEffect "Customers are angry" [reviewed: ("They shout")];
        node lost: UndesirableEffect "We lose money";
        edge a -> j; edge b -> j; edge other -> late; edge late -> angry; edge angry -> lost; edge far -> lost;
        edge j -> late [causeSufficiency: (open "Always?", dismissed "Holidays")];
    }
    """

private func review(figures: Bool = true) throws -> Report {
    try makeTestApp().parseGraph(tree).report(.review, figures: figures)
}

@Suite("Review report figures")
struct ReviewReportTest {
    @Test("Each box and claim it has something to say about has a figure where it is named, the merely listed ones none")
    func captions() throws {
        let claim = #"If "Nobody plans" and "Work is hard", then "We are late"."#
        #expect(try review().figures.map { $0.caption } == [#""Nobody plans""#, claim, #""Customers are angry""#, claim])
    }

    @Test("A figure shows the element and what is around it, and nothing further off")
    func neighbourhood() throws {
        let figures = try review().figures.map(ids)
        try #require(figures.count == 4)
        #expect(figures[0] == ["a", "b", "j", "late"])
        #expect(figures[1] == ["a", "b", "j", "late", "other", "angry"])
        #expect(figures[2] == ["late", "angry", "lost"])
    }

    @Test("The figure stands between the name and what is said about it")
    func text() throws {
        let written = makeTestApp().ports.reportWriter.write(try review(), pictures: ["1.svg", "2.svg", "3.svg", "4.svg"])
        #expect(written.contains("**\"Nobody plans\"**\n\n![\"Nobody plans\"](<1.svg>)\n\n- Clarity\n  - open: Who?\n"))
    }

    @Test("A report that is wanted without figures does not make them")
    func textOnly() throws {
        #expect(try review(figures: false).figures.isEmpty)
    }
}
