import Testing

@testable import App
@testable import VGraph

private let late = """
    vgraph t: CRT "Late" {
        node effect: UndesirableEffect "We are late" [description: "Three weeks on average"];
        node plan: Changeable "Nobody plans" [url: "https://example.com/plan"]; node rest: Given "Work takes time";
        node j: AndJunctor;
        node angry: UndesirableEffect "Customers leave";
        edge plan -> j; edge rest -> j; edge j -> effect; edge effect -> angry;
    }
    """

private let c4 = """
    vgraph t: C4 "T" {
        node p: Person "P"; group s: SoftwareSystem "S" { node w: Container "W"; } edge p -> w;
    }
    """

private func markdown(_ name: String, of vgl: String = late, types: [String] = [], reach: String? = nil) throws -> String {
    try makeTestApp().report(name, of: vgl, nodeTypes: types, reach: reach).text
}

private func figures(_ kind: Report.Kind, _ parameters: Report.Parameters = .init(), of vgl: String = late) throws -> [Report.Figure] {
    try makeTestApp().parseGraph(vgl).report(kind, parameters).figures
}

private func ids(_ figure: Report.Figure) -> Set<String> { Set(figure.graph.nodes.map { $0.id }) }

@Suite("Overview report")
struct OverviewReportTest {
    @Test("Without types it is one picture and one table of the whole diagram, with no row for an AND")
    func whole() throws {
        #expect(
            try markdown("overview") == """
                # Overview: Late

                | Name | Type | Description |
                | --- | --- | --- |
                | We are late | UndesirableEffect | Three weeks on average |
                | [Nobody plans](<https://example.com/plan>) | Changeable |  |
                | Work takes time | Given |  |
                | Customers leave | UndesirableEffect |  |

                """)
        let shown = try figures(.overview)
        #expect(shown.map { $0.caption } == ["The whole diagram"])
        #expect(shown.map(ids) == [["effect", "plan", "rest", "j", "angry"]])
    }

    @Test("Given types, it holds only their nodes, in the order asked for, and no empty column")
    func chosenTypes() throws {
        #expect(
            try markdown("overview", types: ["Given", "Changeable"]) == """
                # Overview: Late

                | Name | Type |
                | --- | --- |
                | Work takes time | Given |
                | [Nobody plans](<https://example.com/plan>) | Changeable |

                """)
        let shown = try figures(.overview, .init(nodeTypes: ["Given", "Changeable"]))
        #expect(shown.map { $0.caption } == ["Given, Changeable"])
        #expect(shown.map(ids) == [["plan", "rest"]])
    }

    @Test("A detailed node has a row like any other")
    func detailedNode() throws {
        #expect(try markdown("overview", of: c4, types: ["SoftwareSystem"]).contains("| S | SoftwareSystem |"))
    }

    @Test("Types without nodes are said to have none")
    func noNodes() throws {
        let text = try markdown("overview", of: #"vgraph t: CRT "T" { }"#, types: ["Given"])
        #expect(text == "# Overview: T\n\nThe diagram has no nodes of type Given.\n")
        #expect(try markdown("overview", of: #"vgraph t: CRT "T" { }"#) == "# Overview: T\n\nThe diagram has no nodes.\n")
    }
}

@Suite("Details report")
struct DetailsReportTest {
    @Test("Each node of a type has a section with what leads to it")
    func sections() throws {
        #expect(
            try markdown("details", types: ["UndesirableEffect"]) == """
                # Details: Late

                ## UndesirableEffect

                ### We are late

                | Name | Type | Description |
                | --- | --- | --- |
                | We are late | UndesirableEffect | Three weeks on average |
                | [Nobody plans](<https://example.com/plan>) | Changeable |  |
                | Work takes time | Given |  |

                ### Customers leave

                | Name | Type | Description |
                | --- | --- | --- |
                | We are late | UndesirableEffect | Three weeks on average |
                | [Nobody plans](<https://example.com/plan>) | Changeable |  |
                | Work takes time | Given |  |
                | Customers leave | UndesirableEffect |  |

                """)
        let shown = try figures(.details, .init(nodeTypes: ["UndesirableEffect"]))
        #expect(shown.map { $0.caption } == ["We are late", "Customers leave"])
        #expect(shown.map(ids) == [["effect", "plan", "rest", "j"], ["effect", "plan", "rest", "j", "angry"]])
    }

    @Test("The reach is written as in a view")
    func reach() throws {
        let text = try markdown("details", types: ["UndesirableEffect"], reach: "downstream 1")
        #expect(text.contains("Customers leave") && !text.contains("Nobody plans"))
    }

    @Test("A detailed node is shown as its box")
    func detailedNode() throws {
        let shown = try figures(.details, .init(nodeTypes: ["SoftwareSystem"]), of: c4)
        #expect(shown.map { $0.caption } == ["S"])
        #expect(shown.first?.graph.groups.map { $0.id.id } == ["s"])
    }

    @Test("A report without figures does not make them")
    func textOnly() throws {
        let report = try makeTestApp().parseGraph(late).report(.details, .init(nodeTypes: ["Given"]), figures: false)
        #expect(report.figures.isEmpty)
    }
}

@Suite("Report parameters")
struct ReportParametersTest {
    private let crtTypes = ["UndesirableEffect"]

    @Test("A type the notation does not have is refused, and those it has are named", arguments: ["overview", "details"])
    func unknownType(_ name: String) throws {
        let error = try #require(throws: VError.self) { try markdown(name, types: ["Effect"]) }
        #expect("\(error)".contains("'Effect'") && "\(error)".contains("UndesirableEffect"))
    }

    @Test("Details needs a type, and names those there are")
    func missingTypes() throws {
        let error = try #require(throws: VError.self) { try markdown("details") }
        #expect("\(error)".contains("UndesirableEffect"))
    }

    @Test("A parameter the report does not take is refused")
    func notTaken() {
        #expect(throws: VError.reportTakesNo(parameter: "node types", report: "review")) { try markdown("review", types: crtTypes) }
        #expect(throws: VError.reportTakesNo(parameter: "node types", report: "findings")) { try markdown("findings", types: crtTypes) }
        #expect(throws: VError.reportTakesNo(parameter: "reach", report: "overview")) { try markdown("overview", reach: "upstream 1") }
    }
}
