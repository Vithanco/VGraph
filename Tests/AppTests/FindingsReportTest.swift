import Testing

@testable import App
@testable import VGraph

private let late = """
    vgraph t: CRT "Late" {
        node a: Changeable "Nobody plans"; node b: Changeable "Work starts late"; node c: UndesirableEffect "We are late";
        node far: Changeable "Far away"; node j: AndJunctor;
        edge a -> b; edge b -> j; edge j -> c; edge far -> a;
    }
    """

private func findings(_ vgl: String) throws -> Report {
    try makeTestApp().parseGraph(vgl).report(.findings)
}

@Suite("Findings report")
struct FindingsReportTest {
    @Test("Each problem is a section with a figure, errors first, and metrics are listed")
    func text() throws {
        let written = makeTestApp().ports.reportWriter.write(try findings(late), pictures: ["1.svg", "2.svg", "3.svg"])
        #expect(
            written.hasPrefix(
                """
                # Findings: Late

                Errors: 2. Warnings: 1.

                ## Errors

                ### Edge from "Nobody plans" to "Work starts late" uses an invalid edge type for this notation

                ![Nobody plans → Work starts late](<1.svg>)

                ### Edge from "Far away" to "Nobody plans" uses an invalid edge type for this notation

                ![Far away → Nobody plans](<2.svg>)

                ## Warnings

                ### AND "j" joins only one node — a node is missing, or a direct edge would do

                ![j](<3.svg>)

                ## Metrics

                -\u{20}
                """))
    }

    @Test("A figure shows the nodes around the problem, and nothing further off")
    func neighbourhood() throws {
        let aroundJunctor = try #require(try findings(late).figures.last)
        #expect(Set(aroundJunctor.graph.nodes.map { $0.id }) == ["b", "j", "c"])
    }

    @Test("A problem on a detailed node shows the group that stands for it")
    func detailedNode() throws {
        let graph = try makeTestApp().parseGraph(
            #"vgraph t: C4 "T" { node p: Person "P"; group s: SoftwareSystem "S" { node w: Container "W"; } edge p -> w; }"#)
        let figure = try #require(try graph.figure(of: .node("s")))
        #expect(figure.caption == "S")
        #expect(figure.graph.groups.contains { $0.id.id == "s" })
    }

    @Test("A report that is wanted without figures does not make them")
    func textOnly() throws {
        #expect(try makeTestApp().parseGraph(late).report(.findings, figures: false).figures.isEmpty)
    }

    @Test("Without problems it says so in numbers, and has no figures")
    func clean() throws {
        let report = try findings(#"vgraph t: ConceptMap "T" { }"#)
        #expect(report.figures.isEmpty)
        #expect(makeTestApp().ports.reportWriter.write(report, pictures: []).hasPrefix("# Findings: T\n\nErrors: 0. Warnings: 0.\n"))
    }
}

@Suite("Reports by name")
struct ReportByNameTest {
    @Test func anUnknownNameListsTheReports() {
        let names = ["review", "findings", "overview", "details"]
        #expect(throws: VError.unknownReport("nope", available: names)) { try makeTestApp().report("nope", of: late) }
    }

    @Test func aReviewNeedsANotationWithSentences() {
        #expect(throws: VError.notReviewable) { try makeTestApp().report("review", of: #"vgraph t: IBIS "T" { }"#) }
    }
}
