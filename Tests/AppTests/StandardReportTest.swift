import Testing

@testable import App
@testable import VGraph

private let plan = """
    vgraph t: BBS "Support" {
        node goal: InvestmentObjective "Happier customers";
        node fast: Benefit "Faster replies" [description: "Within a day"]; node fewer: Benefit "Fewer questions";
        node route: BusinessChange "Route by topic"; node write: BusinessChange "Write answers down";
        node tool: Enabler "Ticket system"; node wiki: Enabler "Wiki";
        edge fast -> goal; edge fewer -> goal; edge fewer -> fast;
        edge route -> fast; edge write -> fewer; edge tool -> route; edge wiki -> write;
    }
    """

private func report(of vgl: String = plan, _ parameters: Report.Parameters = .init(), figures: Bool = true) throws -> Report {
    try makeTestApp().parseGraph(vgl).report(.standard, parameters, figures: figures)
}

@Suite("Standard report")
struct StandardReportTest {
    @Test("For a BBS it lists the benefits, then each with everything it needs")
    func benefits() throws {
        #expect(
            try makeTestApp().report("standard", of: plan).text == """
                # Support

                ## Benefit

                | Name | Description |
                | --- | --- |
                | Faster replies | Within a day |
                | Fewer questions |  |

                ### Faster replies

                | Name | Type | Description |
                | --- | --- | --- |
                | Faster replies | Benefit | Within a day |
                | Fewer questions | Benefit |  |
                | Route by topic | BusinessChange |  |
                | Write answers down | BusinessChange |  |
                | Ticket system | Enabler |  |
                | Wiki | Enabler |  |

                ### Fewer questions

                | Name | Type |
                | --- | --- |
                | Fewer questions | Benefit |
                | Write answers down | BusinessChange |
                | Wiki | Enabler |

                """)
    }

    @Test("It opens with a picture of the whole diagram, and has one of each benefit's predecessors")
    func pictures() throws {
        let figures = try report().figures
        #expect(figures.map { $0.caption } == ["The whole diagram", "Faster replies", "Fewer questions"])
        #expect(
            figures.map(ids) == [
                ["goal", "fast", "fewer", "route", "write", "tool", "wiki"],
                ["fast", "fewer", "route", "write", "tool", "wiki"],
                ["fewer", "write", "wiki"],
            ])
        #expect(try report(figures: false).figures.isEmpty)
    }

    @Test("Types and a reach that are asked for replace the notation's own")
    func parameters() throws {
        let figures = try report(.init(nodeTypes: ["Enabler"], reach: .downstream(.steps(1)))).figures
        #expect(figures.dropFirst().map(ids) == [["tool", "route"], ["wiki", "write"]])
    }

    @Test("A diagram without benefits is said to have none")
    func noBenefits() throws {
        let text = try makeTestApp().report("standard", of: #"vgraph t: BBS "T" { node goal: InvestmentObjective "G"; }"#).text
        #expect(text == "# T\n\nThe diagram has no nodes of type Benefit.\n")
    }

    @Test("A notation that names no types has to be given some")
    func noStandardTypes() throws {
        let ibis = #"vgraph t: IBIS "T" { node q: Question "Q"; }"#
        #expect(throws: VError.self) { try report(of: ibis) }
        #expect(try report(of: ibis, .init(nodeTypes: ["Question"])).figures.count == 2)
    }

    @Test("A notation names only node types it has")
    func namesItsOwnTypes() {
        for (id, entry) in NotationRegistry.entries {
            let own = entry.nodeTypeDefinitions.map { $0.nodeType }
            #expect(entry.reportedNodeTypes.allSatisfy { own.contains($0) }, "\(id)")
        }
    }
}
