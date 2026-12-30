import Foundation
import TestSupport
import Testing
import VGraph
import VGraphSVG

@testable import App

private func path(of icon: String) -> String {
    BuiltinIcons.artwork(for: icon)?.path ?? "<no artwork for \(icon)>"
}

private func occurrences(of needle: String, in text: String) -> Int {
    text.components(separatedBy: needle).count - 1
}

private func icon(in svg: String, filledWith hex: String) -> Bool {
    svg.range(of: #"<use[^>]*fill="\#(hex)""#, options: .regularExpression) != nil
}

private func rects(filledWith hex: String, in svg: String) -> [VRect] {
    let number = "([-0-9.]+)"
    let pattern =
        #"<rect x="\#(number)" y="\#(number)" width="\#(number)" height="\#(number)"(?: rx="[-0-9.]+")? fill="\#(hex)""#
    let regex = try! NSRegularExpression(pattern: pattern)
    return regex.matches(in: svg, range: NSRange(svg.startIndex..., in: svg)).map { match in
        let value = { (group: Int) in Double(svg[Range(match.range(at: group), in: svg)!])! }
        return VRect(x: value(1), y: value(2), width: value(3), height: value(4))
    }
}

@Suite("Rendered node type badges")
struct NodeTypeBadgeRenderTests {

    private let question = """
        vgraph g: IBIS "T" {
            node q1: Question "Why?";
        }
        """

    private func render(_ vgl: String, darkMode: Bool = false) throws -> String {
        try VGraphTestApp().renderGraph(vgl, darkMode: darkMode).rendered
    }

    @Test("Given a node with a node type badge, when rendered, then its icon is drawn from a symbol and no text is written for it")
    func theIconIsDrawnNotTyped() throws {
        let svg = try render(question)

        #expect(svg.contains(path(of: "question")))
        #expect(!svg.contains(">?</text>"))
    }

    @Test("Given nodes of type need, answer and undesirable-effect, when rendered, then the shared artwork is written once")
    func aSharedArtworkIsWrittenOnce() throws {
        let vgl = """
            vnotation Shared {
                node type: Need   [nodeStyle: iconWithText, backgroundColor: "#cc3333", icon: "need"]
                node type: Answer [nodeStyle: iconWithText, backgroundColor: "#339933", icon: "answer"]
                node type: Ude    [nodeStyle: iconWithText, backgroundColor: "#3366cc", icon: "undesirable-effect"]
                edge type: rel from: Need to: Answer
            }

            vgraph s: Shared "S" {
                node a: Need "A";
                node b: Answer "B";
                node c: Ude "C";
            }
            """
        let svg = try render(vgl)

        #expect(occurrences(of: path(of: "need"), in: svg) == 1)
    }

    @Test("Given a badged node with long text, when rendered, then its type chip straddles the top border, 10px in, short of the right corner")
    func theTypeChipStraddlesTheTopBorder() throws {
        let svg = try render(
            """
            vgraph g: IBIS "T" {
                node q1: Question "Why does a long question make its node far wider than its type chip?";
            }
            """)

        let chip = try #require(rects(filledWith: "#f0ebff", in: svg).first)
        let body = try #require(rects(filledWith: "#ffffff", in: svg).first)
        #expect(chip.origin.y + chip.size.height / 2 == body.origin.y)
        #expect(chip.origin.x == body.origin.x + 10)
        #expect(chip.maxX < body.maxX - 12)
    }

    @Test("Given a short text under a long type name, when rendered, then the card is wide enough for its chip to clear both top corners")
    func theChipClearsBothTopCorners() throws {
        let svg = try render(
            """
            vgraph g: BBS "T" {
                node c: BusinessChange "A";
            }
            """)

        let chip = try #require(rects(filledWith: "#fff4e5", in: svg).first)
        let body = try #require(rects(filledWith: "#ffffff", in: svg).first)
        #expect(body.maxX - chip.maxX >= chip.origin.x - body.origin.x - 0.01)
    }

    @Test("Given a node with a node type badge, when rendered, then its text is in ink, not in its type's colour")
    func theNodeTextIsInk() throws {
        let svg = try render(question)

        #expect(svg.range(of: ##"<text[^>]*fill="#18160f"[^>]*>Why\?</text>"##, options: .regularExpression) != nil)
    }

    @Test(
        "Given a Decision, when rendered, then its card is filled and its text stands out from the fill",
        arguments: [false, true])
    func aDecisionIsFilled(darkMode: Bool) throws {
        let (fillColor, textColor) = (Notations.Ibis.decisionBorder, SemanticColor.badgeIcon)
        let (fill, text) = darkMode ? (fillColor.darkHex, textColor.darkHex) : (fillColor.lightHex, textColor.lightHex)
        let svg = try render(#"vgraph g: IBIS "T" { node d: Decision "Go"; }"#, darkMode: darkMode)

        #expect(rects(filledWith: fill, in: svg).count == 1)
        #expect(
            svg.range(of: ##"<text[^>]*fill="\##(text)"[^>]*font-weight="600"[^>]*>Go</text>"##, options: .regularExpression)
                != nil)
        #expect(svg.contains(path(of: "outcome")))
    }

    @Test("Given a node with a node type badge, when rendered, then its text is medium, unless its author says otherwise")
    func theNodeTextIsMedium() throws {
        let asRegular = question.replacingOccurrences(of: "\"Why?\"", with: "\"Why?\" [fontWeight: regular]")

        #expect(try drawnWeight(of: "Why?", in: render(question)) == "500")
        #expect(try drawnWeight(of: "Why?", in: render(asRegular)) == nil)
    }

    @Test("Given a node type badge, when rendered in light mode, then the icon is white")
    func theIconIsWhiteInLightMode() throws {
        #expect(icon(in: try render(question), filledWith: "#ffffff"))
    }

    @Test("Given a node type badge, when rendered in dark mode, then the icon is the dark --badge-icon colour")
    func theIconIsNearBlackInDarkMode() throws {
        #expect(icon(in: try render(question, darkMode: true), filledWith: "#14120f"))
    }

    @Test("Given a node type badge naming an icon nobody has, when rendered, then the placeholder is drawn and the diagram survives")
    func anUnknownIconDrawsThePlaceholder() throws {
        let app = VGraphTestApp()
        var graph = try app.parseGraph(question)
        let badge = NodeStyleLayout.iconAccentStrip(
            backgroundColor: .literal(lightHex: "#eeeeee"), borderColor: .literal(lightHex: "#336699"),
            textColor: .literal(lightHex: "#222222"), icon: "no.such.icon", typeName: "Question")
        graph = try graph.setting(node: Node(rawValue: "q1"), attribute: Attributes.Node.style(badge))

        let svg = try app.renderGraph(graph: graph, sourceVGL: "").rendered

        #expect(svg.contains(IconArtwork.missing.path))
        #expect(svg.contains("Why?"))
    }

    @Test("Given a graph without node type badges or Arithmetic nodes, when rendered, then no badge icon symbols are written")
    func noBadgesMeansNoBadgeSymbols() throws {
        let svg = try render(
            """
            vgraph c: C4 "T" {
                node s: SoftwareSystem "S";
            }
            """)

        let written = BuiltinIcons.names.filter { svg.contains(path(of: $0)) }
        #expect(written.isEmpty, "symbols written for \(written.sorted())")
    }
}
