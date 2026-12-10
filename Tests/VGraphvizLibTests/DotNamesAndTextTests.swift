import App
import TestSupport
import Testing
import VGraph

@testable import VGraphvizLib

struct DotNamesAndTextTests {

    @Test(
        "Given an id that means something else in DOT, when the diagram is laid out, then its node, edge and group are placed",
        arguments: ["graph", "digraph", "subgraph", "strict", "Node", "EDGE", "my-id"])
    func anyIdIsLaidOut(id: String) throws {
        let source = { (node: String, group: String) in
            """
            vgraph g: IBIS {
                group \(group) "Group" { node \(node): Question "Why?"; }
                node other: Answer "Because";
                edge other -> \(node);
            }
            """
        }
        let plain = try Placed(source("plain", "grp"), node: "plain", group: "grp")
        #expect(try Placed(source(id, "grp"), node: id, group: "grp") == plain)
        #expect(try Placed(source("plain", id), node: "plain", group: id) == plain)
    }

    private struct Placed: Equatable {
        let node: VPoint
        let edge: [VPoint]
        let group: VRect

        init(_ source: String, node: String, group: String) throws {
            let graph = try VGraphTestApp().layoutGraph(source)
            let edge = try #require(graph.edges.first)
            self.node = try graph.get(
                node: #require(graph.nodes.first { $0.id.description == node }), attribute: Attributes.Node.layoutedPos)
            self.edge = try graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData).splinePoints
            self.group = try graph.get(
                group: #require(graph.groups.first { $0.id.description == group }), attribute: Attributes.Group.layoutedBounds)
        }
    }

    @Test("Given aligned nodes whose ids mean something else in DOT, when they are laid out, then they share a rank")
    func alignedNodesMayHaveAnyId() throws {
        let graph = try VGraphTestApp().layoutGraph(
            """
            vgraph g: IBIS {
                node my-id: Question "One" [alignGroup: "x"];
                node graph: Answer "Two" [alignGroup: "x"];
                edge graph -> my-id;
            }
            """)
        let heights = try graph.nodes.map { try graph.get(node: $0, attribute: Attributes.Node.layoutedPos).y }
        #expect(heights.count == 2 && heights[0] == heights[1])
    }

    static let awkward = [#"C:\"#, #"a "quoted\" word"#, #"C:\new"#, #"\N\G\\"#]

    @Test("Given text with backslashes, when it is laid out, then every label has room for the text as drawn", arguments: awkward, ["TB", "LR"])
    func backslashesAreText(text: String, direction: String) throws {
        let vgl = StringEscaping.escape(text)
        let graph = try VGraphTestApp().layoutGraph(
            """
            vgraph g: C4 "\(vgl)" {
                layoutDirection: \(direction);
                group grp "\(vgl)" { node a: Person "\(vgl)"; }
                node b: Person "B";
                edge a -> b "\(vgl)" [headlabel: "\(vgl)", taillabel: "\(vgl)"];
            }
            """)
        let title = try graph.get(group: Group.root, attribute: Attributes.Group.labelLayoutedSize)
        #expect(abs(title.width - TextSizeEstimator.estimateWidth(text: text, font: graph.font(of: Group.root))) < 0.01)
        let group = try #require(graph.groups.first { $0.id.description == "grp" })
        let plainHeight = Attributes.Group.fontsize.defaultValue * 1.2
        #expect(abs(try graph.get(group: group, attribute: Attributes.Group.labelLayoutedSize).height - plainHeight) < 0.01)
        let edge = try graph.get(edge: #require(graph.edges.first).id, attribute: Attributes.Edge.layoutData)
        #expect(edge.label != nil)
        #expect(edge.headLabel?.text == text)
        #expect(edge.tailLabel?.text == text)
    }

    @Test("Given text with backslashes, when the diagram is exported, then another Graphviz can read it", arguments: awkward)
    func theExportIsValidDot(text: String) throws {
        let vgl = StringEscaping.escape(text)
        let graph = try VGraphTestApp().parseGraph(
            "vgraph g: C4 \"\(vgl)\" { group my-group \"\(vgl)\" { node graph: Person \"\(vgl)\"; } }")
        let dot = try DotExporter().export(graph: graph)
        let layout = try GraphvizLibLayoutEngine().computeLayout(dot: dot, engine: "dot")
        #expect(layout.nodePositions["graph"] != nil)
        #expect(layout.groupLayouts["my-group"] != nil)
    }
}
