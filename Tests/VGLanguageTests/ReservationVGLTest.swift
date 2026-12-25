import Testing

@testable import VGLanguage
@testable import VGraph

private func roundTrip(_ source: String) throws -> String {
    let graph = try VGraphParser(logger: NoOpLogger()).parse(source: source)
    return try VGLExporter().export(graph: graph)
}

private func tree(edge attributes: String = "", box: String = "") -> String {
    """
    vgraph t: CRT "T" {
        node a: Changeable "A"\(box);
        node b: UndesirableEffect "B";
        edge a -> b\(attributes);
    }
    """
}

@Suite("Reservations in VGL")
struct ReservationVGLTest {

    @Test("One entry stays on the line; several get a line each")
    func layout() throws {
        let one = try roundTrip(tree(box: #" [clarity: (open "Which A?")]"#))
        #expect(one.contains(#"node a: Changeable "A" [clarity: (open "Which A?")]"#))

        let several = try roundTrip(
            tree(edge: #" [causeSufficiency: (accepted "Too much", open, dismissed "Interruptions" because "Hardly any")]"#))
        #expect(
            several.contains(
                """
                \tedge a -> b [causeSufficiency: (
                \t\taccepted "Too much",
                \t\topen,
                \t\tdismissed "Interruptions" because "Hardly any"
                \t)]
                """))
    }

    @Test("What is written reads back the same, whatever a text contains")
    func stable() throws {
        let once = try roundTrip(
            tree(edge: #" [tautology: (open "a \"b\" | (c), d // e \\", answered "f" because "g)"), reviewed: (if "A", then "B")]"#))
        #expect(once.contains(#"open "a \"b\" | (c), d // e \\""#))
        #expect(once.contains(#"answered "f" because "g)""#))
        #expect(try roundTrip(once) == once)
    }

    @Test("A comment after the element and one before the next stay where they were")
    func comments() throws {
        let once = try roundTrip(
            """
            vgraph t: CRT "T" {
                node a: Changeable "A" [clarity: (
                    open "x",
                    open "y"
                )] // after a
                // before b
                node b: UndesirableEffect "B";
                edge a -> b;
            }
            """)
        #expect(once.contains(")]  // after a\n\t// before b\n\tnode b"))
        #expect(try roundTrip(once) == once)
    }

    @Test("An empty list is the same as none")
    func empty() throws {
        #expect(try !roundTrip(tree(box: " [clarity: ()]")).contains("clarity"))
    }

    @Test("Only the attributes that hold a list take one")
    func elsewhere() {
        #expect(throws: (any Error).self) { try roundTrip(tree(box: #" [url: (open "x")]"#)) }
    }

    @Test("A list that is not closed is refused")
    func unclosed() {
        #expect(throws: (any Error).self) { try roundTrip(tree(box: #" [clarity: (open "x"]"#)) }
    }

    @Test("A quoted list VGL could not read bare stays quoted, so the file opens again", arguments: ["ä", "node", "1"])
    func notAName(word: String) throws {
        let once = try roundTrip(tree(box: #" [clarity: "(\#(word) \"x\")"]"#))
        #expect(once.contains(#"clarity: "("#))
        #expect(try roundTrip(once) == once)
    }

    @Test("An unknown state is kept and reported")
    func unknownState() throws {
        let source = tree(box: #" [clarity: (maybe "x")]"#)
        #expect(try roundTrip(source).contains(#"clarity: (maybe "x")"#))
        let graph = try VGraphParser(logger: NoOpLogger()).parse(source: source)
        #expect(Notations.analyzeQuality(graph: graph).model.contains { $0.message.contains("not a valid Reservation") })
    }

    @Test("In the editor a state reads as a value and because as a keyword")
    func highlighting() {
        let html = VGraphParser(logger: NoOpLogger()).semanticHighlightHTML(
            source: tree(box: #" [clarity: (dismissed "x" because "y")]"#))
        #expect(html.contains(#"<span class="vg-val">dismissed</span>"#))
        #expect(html.contains(#"<span class="vg-kw">because</span>"#))
    }
}
