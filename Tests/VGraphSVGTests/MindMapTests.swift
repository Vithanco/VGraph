import TestSupport
import Testing

@testable import App
@testable import VGraph

struct MindMapTests {
    private typealias MindMap = Notations.MindMap

    private func map(_ more: String = "", header: String = "vgraph t: MindMap \"T\"", leaf: String = "") -> String {
        """
        \(header) {
            node trip: Topic "A week in Porto";
            node stay: Node "Where to stay";
            node ribeira: Node "Ribeira"\(leaf);
            edge trip -> stay;
            edge stay -> ribeira;
            \(more)
        }
        """
    }

    private func look(_ id: String, in source: String) throws -> NodeStyleLayout {
        try VGraphTestApp().layoutGraph(source).get(node: Node(rawValue: id), attribute: Attributes.Node.style)
    }

    private func hasFrame(_ id: String, in source: String) throws -> Bool {
        try look(id, in: source).walk { layout in
            guard case .frame = layout else { return nil }
            return true
        } ?? false
    }

    private func findings(_ source: String) throws -> [String] {
        Notations.analyzeQuality(graph: try VGraphTestApp().parseGraph(source)).messages.map { $0.message }
    }

    // MARK: - Looks

    @Test func aNodeIsBoxedOnlyWhileSomethingHangsOnIt() throws {
        #expect(try hasFrame("trip", in: map()))
        #expect(try hasFrame("stay", in: map()))
        #expect(try !hasFrame("ribeira", in: map()))
        #expect(try hasFrame("ribeira", in: map("node view: Node \"With a view\"; edge ribeira -> view;")))
    }

    @Test func aLeafKeepsTheTextColourItsAuthorGave() throws {
        let color: SemanticColor? = try look("ribeira", in: map(leaf: " [fontColor: \"#aa0000\"]")).walk { layout in
            guard case .nodeText(let color) = layout else { return nil }
            return color
        }
        #expect(color?.resolve(darkMode: false) == VColor(hexString: "#aa0000"))
        #expect(try !hasFrame("ribeira", in: map(leaf: " [fontColor: \"#aa0000\"]")))
    }

    @Test func aLeafWithABackgroundColourKeepsABoxToShowItOn() throws {
        #expect(try hasFrame("ribeira", in: map(leaf: " [backgroundColor: \"#ffee00\"]")))
    }

    @Test func aNotationThatRestylesNodeDecidesHowLeavesLook() throws {
        let restyled = """
            vnotation Notes extends MindMap {
                node type: Node [nodeStyle: simpleRoundedText, backgroundColor: "#ffee00"]
            }
            """
        #expect(try hasFrame("ribeira", in: map(header: restyled + "\nvgraph t: Notes \"T\"")))
    }

    @Test func linesHaveNoArrowheads() throws {
        let graph = try VGraphTestApp().layoutGraph(map())
        for edge in graph.edges {
            let layout = try graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData)
            #expect(layout.arrowHead == nil && layout.arrowTail == nil)
        }
    }

    @Test func itIsLaidOutToBothSidesUnlessTheAuthorPicksAnother() throws {
        let app = VGraphTestApp()
        #expect(try app.parseGraph(map()).get(attribute: Attributes.Group.layoutDirection) == .bothSides)
        #expect(try app.parseGraph(map("layoutDirection: radial;")).layoutEngineName == "neato")
    }

    // MARK: - Rules

    @Test func aTreeAroundOneTopicIsClean() throws {
        #expect(try findings(map()).isEmpty)
    }

    @Test func aNodeThatHangsOnNothingIsReported() throws {
        let found = try findings(map("node loose: Node \"Loose\"; node under: Node \"Under it\"; edge loose -> under;"))
        #expect(found.count == 1)
        #expect(found.first?.contains("Loose") == true)
    }

    @Test func aSecondTopicIsReported() throws {
        let found = try findings(map("node other: Topic \"Another\"; node n: Node \"N\"; edge other -> n;"))
        #expect(found.count == 1)
    }

    @Test func aSecondParentIsReported() throws {
        let found = try findings(map("node food: Node \"Food\"; edge trip -> food; edge food -> ribeira;"))
        #expect(found.count == 1)
    }
}
