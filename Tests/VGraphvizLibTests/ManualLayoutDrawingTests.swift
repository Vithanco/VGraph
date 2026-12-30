import TestSupport
import Testing
import VGraph

@testable import VGraphvizLib

@Suite("Drawing a manual layout")
struct ManualLayoutDrawingTests {

    private func map(_ settings: String = "layout: manual;", more: String = "") -> String {
        """
        vgraph t: IBIS "Team offsite" {
            \(settings)
            node where: Question "Where should we hold the offsite?" [position: "300,0"];
            node hut: Answer "In the hut" [position: "40,170"];
            node city: Answer "In the city" [position: "520,90"];
            node cheap: Pro "It is cheap" [position: "-20,400"];
            edge where -> hut; edge where -> city; edge hut -> cheap;
            \(more)
        }
        """
    }

    private func box(_ id: String, in graph: VGraph) throws -> VRect {
        try #require(graph.layoutedBox(of: Node(rawValue: id)))
    }

    private func frame(_ id: String, in graph: VGraph) throws -> VRect {
        try graph.get(group: Group(rawValue: id), attribute: Attributes.Group.layoutedBounds)
    }

    private func expect(_ box: VRect, at x: Double, _ y: Double, _ source: SourceLocation = #_sourceLocation) {
        #expect(abs(box.minX - x) < 0.05 && abs(box.minY - y) < 0.05, "\(box)", sourceLocation: source)
    }

    @Test(
        "Given a manual layout, when it is drawn, then every node's corner is at its position",
        arguments: [
            "", "layoutDirection: leftToRight;", "layoutDirection: bothSides;", "layoutDirection: radial;", "splines: ortho;", "splines: line;",
            "layoutEngine: circo;", "overlap: \"scale\";",
        ])
    func nodesAreWhereTheAuthorPutThem(setting: String) throws {
        let graph = try VGraphTestApp().layoutGraph(map("layout: manual; " + setting))
        expect(try box("where", in: graph), at: 300, 0)
        expect(try box("hut", in: graph), at: 40, 170)
        expect(try box("city", in: graph), at: 520, 90)
        expect(try box("cheap", in: graph), at: -20, 400)
        #expect(try graph.edges.allSatisfy { try !graph.get(edge: $0.id, attribute: Attributes.Edge.layoutData).splinePoints.isEmpty })
    }

    @Test("Given two nodes the author put on each other, when they are drawn, then neither is pushed away")
    func overlapIsTheAuthorsChoice() throws {
        let graph = try VGraphTestApp().layoutGraph(map(more: #"node over: Con "Too far" [position: "45,175"]; edge hut -> over;"#))
        expect(try box("hut", in: graph), at: 40, 170)
        expect(try box("over", in: graph), at: 45, 175)
        expect(try box("cheap", in: graph), at: -20, 400)
    }

    @Test("Given a line whose straight path crosses a node, when it is drawn, then it goes around it")
    func linesGoAroundNodes() throws {
        let graph = try VGraphTestApp().layoutGraph(
            """
            vgraph t: IBIS "T" {
                layout: manual;
                node q: Question "Why?" [position: "0,0"];
                node between: Question "In between?" [position: "-10,150"];
                node a: Answer "Because" [position: "0,300"];
                edge q -> a;
            }
            """)
        let obstacle = try box("between", in: graph)
        let line = try graph.get(edge: #require(graph.edges.first).id, attribute: Attributes.Edge.layoutData)
        #expect(!line.splinePoints.contains { $0.x > obstacle.minX && $0.x < obstacle.maxX && $0.y > obstacle.minY && $0.y < obstacle.maxY })
        #expect(line.splinePoints.contains { $0.x < obstacle.minX || $0.x > obstacle.maxX })
    }

    @Test("Given two nodes on each other, when a line's straight path crosses a third, then it still goes around it")
    func touchingNodesDoNotStraightenOtherLines() throws {
        let graph = try VGraphTestApp().layoutGraph(
            """
            vgraph t: IBIS "T" {
                layout: manual;
                node q: Question "Why?" [position: "0,0"];
                node between: Question "In between?" [position: "-10,150"];
                node a: Answer "Because" [position: "0,300"];
                node pro: Pro "Cheap" [position: "600,300"];
                node con: Con "Slow" [position: "605,305"];
                edge q -> a;
            }
            """)
        let obstacle = try box("between", in: graph)
        let line = try graph.get(edge: #require(graph.edges.first).id, attribute: Attributes.Edge.layoutData)
        #expect(line.splinePoints.contains { $0.x < obstacle.minX || $0.x > obstacle.maxX })
    }

    /// `splines: true` has Graphviz work every line out against every node, which takes seconds on a large map.
    @Test(
        "Given lines that cross none, one or many nodes, when they are drawn, then they cross no node and are about as short as the ones Graphviz finds"
    )
    func linesAreAboutAsShortAsGraphvizFindsThem() throws {
        let questions = (0..<24).map { index in
            #"node a\#(index): Question "Question \#(index)" [position: "\#(index % 6 * 170 + index / 6 * 23),\#(index / 6 * 120)"];"#
        }
        let edges = [(0, 1), (0, 2), (0, 7), (0, 23), (5, 18), (6, 11), (3, 21), (12, 4), (1, 13), (17, 14), (9, 9), (22, 23), (23, 22)]
        func drawn(_ setting: String) throws -> VGraph {
            try VGraphTestApp().layoutGraph(
                """
                vgraph t: IBIS "T" {
                    layout: manual; \(setting)
                    \(questions.joined(separator: "\n"))
                    \(edges.map { "edge a\($0.0) -> a\($0.1);" }.joined(separator: " "))
                }
                """)
        }
        func drawnLine(_ edge: Edge, in graph: VGraph) throws -> [VPoint] {
            try graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData).drawnLine()
        }
        func length(_ line: [VPoint]) -> Double { zip(line, line.dropFirst()).reduce(0) { sum, piece in sum + (piece.1 - piece.0).length } }

        let (quick, whole) = (try drawn(""), try drawn("splines: \"true\";"))
        #expect(quick.edges.count == edges.count)
        for edge in quick.edges {
            let line = try drawnLine(edge, in: quick)
            let (own, graphviz) = (length(line), length(try drawnLine(edge, in: whole)))
            #expect(own <= graphviz * 1.03, "\(edge): \(own), \(graphviz)")
            for node in quick.nodes where node != edge.from && node != edge.to {
                let box = try box(node.id, in: quick)
                #expect(!zip(line, line.dropFirst()).contains { box.isCrossed(from: $0, to: $1) }, "\(edge) crosses \(node)")
            }
        }
    }

    @Test(
        "Given positions in a diagram that arranges itself, when it is drawn, then they change nothing", arguments: ["", "layoutDirection: radial;"])
    func autoIgnoresPositions(setting: String) throws {
        let positioned = map(setting)
        let plain = positioned.replacing(/\ \[position: "[^"]*"\]/, with: "")
        #expect(plain != positioned)
        let app = VGraphTestApp()
        let (one, other) = (try app.layoutGraph(positioned), try app.layoutGraph(plain))
        for node in other.nodes { #expect(one.layoutedBox(of: node) == other.layoutedBox(of: node)) }
    }

    private let grouped = """
        group outer "A rather long name for a group with one small node" {
            node x: Pro "X" [position: "700,300"];
            group inner "Inner" { node y: Con "Y" [position: "700,420"]; node z: Con "Z" [position: "820,440"]; }
        }
        group plain { node lone: Pro "Lone" [position: "700,700"]; }
        """

    @Test("Given groups, when they are drawn, then a frame holds its nodes, its groups and its label")
    func framesHoldTheirMembers() throws {
        let graph = try VGraphTestApp().layoutGraph(map(more: grouped))
        let outer = try frame("outer", in: graph)
        let inner = try frame("inner", in: graph)
        let nodes = try ["y", "z"].map { try box($0, in: graph) }

        #expect(nodes.allSatisfy { inner.contains($0) })
        #expect(outer.contains(inner))
        #expect(outer.contains(try box("x", in: graph)))
        #expect(try inner.minY + 24 <= #require(nodes.map { $0.minY }.min()))
        #expect(outer.width >= UppercaseLabelStyle.groupLabel.width(of: "A rather long name for a group with one small node") + 28)
        let lone = try box("lone", in: graph)
        #expect(try frame("plain", in: graph).minY > lone.minY - 24)
    }

    @Test("Given groups at the edge of the diagram, when it is drawn, then the picture holds their frames and the title stays clear of them")
    func thePictureHoldsTheFrames() throws {
        let graph = try VGraphTestApp().layoutGraph(map(more: grouped))
        let picture = try graph.get(group: Group.root, attribute: Attributes.Group.layoutedBounds)
        for id in ["outer", "inner", "plain"] { #expect(try picture.contains(frame(id, in: graph))) }
        let title = VRect(
            center: try graph.get(group: Group.root, attribute: Attributes.Group.labelLayoutedPos),
            size: try graph.get(group: Group.root, attribute: Attributes.Group.labelLayoutedSize))
        #expect(picture.contains(title))
        #expect(try title.midY > frame("plain", in: graph).maxY)
    }

    @Test(
        "Given a folded group, when it is drawn, then its box starts where its members do",
        arguments: [
            "folded group site \"Site\" {", "folded group site \"Site\" { folded group part \"Part\" {",
        ])
    func aFoldedGroupIsWhereItsMembersAre(opening: String) throws {
        let closing = opening.contains("part") ? "} }" : "}"
        let graph = try VGraphTestApp().layoutGraph(
            map(more: "\(opening) node x: Pro \"X\" [position: \"700,320\"]; node y: Con \"Y\" [position: \"740,300\"]; \(closing) edge city -> x;"))
        expect(try box("site", in: graph), at: 700, 300)
        expect(try box("hut", in: graph), at: 40, 170)
    }
}

extension VRect {
    fileprivate func contains(_ other: VRect) -> Bool {
        minX <= other.minX && minY <= other.minY && maxX >= other.maxX && maxY >= other.maxY
    }
}
