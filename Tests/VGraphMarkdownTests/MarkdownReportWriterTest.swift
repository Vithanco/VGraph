import Testing
import VGraph
import VGraphMarkdown

private func markdown(_ blocks: [Report.Block], pictures: [String] = []) -> String {
    MarkdownReportWriter().write(Report(title: "T", blocks: blocks), pictures: pictures)
}

private func body(_ blocks: [Report.Block], pictures: [String] = []) -> String {
    String(markdown(blocks, pictures: pictures).dropFirst("# T\n\n".count))
}

private func figure(_ caption: String) -> Report.Block {
    .figure(Report.Figure(caption: caption, graph: VGraph()))
}

struct MarkdownReportWriterTest {
    @Test func everyKindOfBlock() {
        let expected = """
            # T

            Some **strong** and [linked](<https://example.com>) text

            ## Section

            - one
              - inner
            - two

            ### Deeper

            | Name | Causes |
            | --- | --- |
            | A | 2 |
            | B |  |

            """
        #expect(
            markdown([
                .paragraph([.plain("Some "), .strong("strong"), .plain(" and "), .link("linked", url: "https://example.com"), .plain(" text")]),
                .section(
                    "Section",
                    [
                        .list([Report.Entry([.plain("one")], [Report.Entry([.plain("inner")])]), Report.Entry([.plain("two")])]),
                        .section("Deeper", [.table(header: ["Name", "Causes"], rows: [[[.plain("A")], [.plain("2")]], [[.plain("B")], []]])]),
                    ]),
            ]) == expected)
    }

    @Test(
        "What an author typed never becomes formatting",
        arguments: [
            ("a*b_c`d<e[f#g~h\\i", ##"a\*b\_c\`d\<e\[f\#g\~h\\i"##),
            ("two\nlines", "two lines"),
            ("1. first", #"1\. first"#),
            ("12) first", #"12\) first"#),
            ("- dash", #"\- dash"#),
            ("+ plus", #"\+ plus"#),
            ("> quote", #"\> quote"#),
            ("    indented", "indented"),
            ("&lt; and &#x23;", ##"\&lt; and \&\#x23;"##),
            ("R & D, 1.5 - 2, a > b", "R & D, 1.5 - 2, a > b"),
            ("2026 was", "2026 was"),
        ])
    func literalText(_ written: String, _ expected: String) {
        #expect(body([.paragraph([.plain(written)])]) == expected + "\n")
        #expect(body([.list([Report.Entry([.plain(written)])])]) == "- \(expected)\n")
    }

    @Test func aTableCellKeepsItsPipe() {
        #expect(
            body([.table(header: ["a|b"], rows: [[[.plain("c|d"), .link("e|f", url: "g|h")]]])]) == "| a\\|b |\n| --- |\n| c\\|d[e\\|f](<g\\|h>) |\n")
    }

    @Test func aLinkSurvivesBracketsAndSpaces() {
        #expect(body([.paragraph([.link("a [b] c", url: "https://x.org/a b<c>")])]) == #"[a \[b\] c](<https://x.org/a b%3Cc%3E>)"# + "\n")
    }

    @Test func headingsStopAtTheSixthLevel() {
        let nested = (0..<7).reduce([Report.Block]()) { inner, _ in [.section("S", inner)] }
        let lines: [Substring] = markdown(nested).split(separator: "\n")
        #expect(lines.map { $0.prefix { $0 == "#" }.count } == [1, 2, 3, 4, 5, 6, 6, 6])
    }

    @Test("Pictures go to the figures in reading order, however deep")
    func pictures() {
        let blocks: [Report.Block] = [.section("S", [figure("first")]), figure("sec]ond")]
        #expect(body(blocks, pictures: ["1.svg", "2 b.svg"]) == "## S\n\n![first](<1.svg>)\n\n![sec\\]ond](<2 b.svg>)\n")
    }

    @Test func withoutPicturesFiguresAreLeftOut() {
        #expect(body([figure("first"), .paragraph([.plain("text")])]) == "text\n")
    }
}
