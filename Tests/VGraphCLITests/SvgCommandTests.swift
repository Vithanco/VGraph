import Testing

@Suite("svg")
struct SvgCommandTests {
    private func svg(_ options: [String] = []) throws -> String {
        let vgl = """
            vgraph t: ConceptMap "T" { defaultView: onlyA; node a: Concept "A"; node b: Concept "B"; }
            vview onlyA { include node a; }
            vview onlyB { include node b; }
            """
        return try #require(try filesWritten(by: ["svg"] + options, for: vgl, to: "out.svg")["out.svg"])
    }

    @Test("It draws the view the diagram names, unless --view names another")
    func defaultView() throws {
        let opened = try svg()
        #expect(opened.contains("id=\"node-a\"") && !opened.contains("id=\"node-b\""))
        let chosen = try svg(["--view", "onlyB"])
        #expect(chosen.contains("id=\"node-b\"") && !chosen.contains("id=\"node-a\""))
    }
}
