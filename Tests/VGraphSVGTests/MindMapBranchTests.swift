import TestSupport
import Testing

@testable import App
@testable import VGraph

struct MindMapBranchTests {

    private func map(branches: Int = 3, settings: String = "", more: String = "") -> String {
        let each = (1...branches).map {
            """
            node b\($0): Node "Branch \($0)"; node l\($0): Node "Leaf \($0)";
            edge trip -> b\($0); edge b\($0) -> l\($0);
            """
        }
        return """
            vgraph t: MindMap "T" {
                \(settings)
                node trip: Topic "A week in Porto";
                \(each.joined(separator: "\n"))
                \(more)
            }
            """
    }

    private func drawn(_ source: String) throws -> VGraph { try VGraphTestApp().layoutGraph(source) }

    private func shown(_ view: String?, of source: String) throws -> VGraph {
        try TransformStep.pipeline(Notations.extensionSteps)(VGraphTestApp().parseGraph(source).displaying(view: view))
    }

    private func light(_ color: SemanticColor?) -> VColor? { color?.resolve(darkMode: false) }

    private func fill(_ id: String, in graph: VGraph) throws -> VColor? {
        light(try graph.get(node: Node(rawValue: id), attribute: Attributes.Node.style).backgroundFill)
    }

    private func edge(_ from: String, _ to: String, in graph: VGraph) throws -> Edge {
        try #require(graph.edges.first { $0.from.id == from && $0.to.id == to })
    }

    private func line(_ from: String, _ to: String, in graph: VGraph) throws -> EdgeLayoutData {
        try graph.get(edge: edge(from, to, in: graph).id, attribute: Attributes.Edge.layoutData)
    }

    private func color(of line: EdgeLayoutData) -> VColor? { line.color.flatMap { try? VColor.fromString($0) } }

    private func box(_ id: String, in graph: VGraph) throws -> VRect {
        let node = Node(rawValue: id)
        return VRect(
            center: try graph.get(node: node, attribute: Attributes.Node.layoutedPos),
            size: try graph.get(node: node, attribute: Attributes.Node.layoutedSize))
    }

    @Test func eachBranchHasTheNextColourInTheOrderOfTheDocument() throws {
        let graph = try drawn(map())
        for number in 1...3 {
            let colors = BranchColors.palette[number - 1]
            #expect(try fill("b\(number)", in: graph) == light(colors.fill))
            #expect(try color(of: line("trip", "b\(number)", in: graph)) == light(colors.line))
            #expect(try color(of: line("b\(number)", "l\(number)", in: graph)) == light(colors.line))
        }
    }

    @Test func theColoursStartAgainWhenTheyRunOut() throws {
        let count = BranchColors.palette.count
        let graph = try drawn(map(branches: count + 1))
        #expect(try fill("b\(count + 1)", in: graph) == fill("b1", in: graph))
        #expect(try fill("b\(count)", in: graph) != fill("b1", in: graph))
    }

    @Test func theTopicStaysTheCentreWhenALooseNodeHasMoreOnIt() throws {
        let loose = (1...9).map { "node x\($0): Node \"Extra \($0)\"; edge loose -> x\($0);" }.joined(separator: "\n")
        let graph = try drawn(map(more: "node loose: Node \"Loose\";\n\(loose)"))
        #expect(try fill("b1", in: graph) == light(BranchColors.palette[0].fill))
        #expect(try fill("x1", in: graph) == nil)
    }

    @Test func theTopicStaysTheCentreWhenAnEdgeLeadsBackToIt() throws {
        let graph = try drawn(map(more: "edge l1 -> trip;"))
        for number in 1...3 {
            #expect(try fill("b\(number)", in: graph) == light(BranchColors.palette[number - 1].fill))
        }
    }

    @Test(arguments: ["bothSides", "topToBottom"])
    func aMainBranchKeepsItsLookWhenItsOwnThoughtsLeadBackToIt(direction: String) throws {
        let source = map(settings: "layoutDirection: \(direction);", more: "edge l1 -> b1;")
        #expect(try fill("b1", in: drawn(source)) == light(BranchColors.palette[0].fill))
        let svg = try rendered(source)
        #expect(try drawnWeight(of: "Branch 1", in: svg) == "500")
        #expect(try drawnWeight(of: "Leaf 1", in: svg) == nil)
    }

    @Test func aColourOrWidthTheAuthorGaveALineStays() throws {
        let graph = try drawn(
            map(more: "node own: Node \"Own\"; edge b1 -> own [color: \"#aa0000\"; penwidth: 5];"))
        let own = try line("b1", "own", in: graph)
        #expect(color(of: own) == VColor(hexString: "#aa0000"))
        #expect(own.penwidth == 5)
        let underline: SemanticColor? = try graph.get(node: Node(rawValue: "own"), attribute: Attributes.Node.style).walk {
            guard case .underline(_, let color) = $0 else { return nil }
            return color
        }
        #expect(light(underline) == VColor(hexString: "#aa0000"))
    }

    @Test func aLineWidthANotationSetsStays() throws {
        let notation = "vnotation Notes extends MindMap {\n edge type: node_to_node from: Node to: Node [penwidth: 5];\n}\n"
        let graph = try drawn(notation + map().replacingOccurrences(of: ": MindMap ", with: ": Notes "))
        #expect(try line("b1", "l1", in: graph).penwidth == 5)
        #expect(try line("trip", "b1", in: graph).penwidth == BranchColors.innerLineWidth)
    }

    @Test func linesAreThickestAtTheTopic() throws {
        let graph = try drawn(map())
        let inner = try #require(try line("trip", "b1", in: graph).penwidth)
        let outer = try #require(try line("b1", "l1", in: graph).penwidth)
        #expect(inner > outer)
    }

    @Test func aViewThatHidesABranchLeavesTheOthersTheirColours() throws {
        let view = "\nvview two {\n include *;\n exclude node b1, l1;\n}\n"
        let whole = try shown(nil, of: map() + view)
        let part = try shown("two", of: map() + view)
        #expect(!part.nodes.contains { $0.id == "b1" })
        #expect(try fill("b2", in: part) == fill("b2", in: whole))
        #expect(try fill("b2", in: part) == light(BranchColors.palette[1].fill))
        for graph in [part, whole] {
            let color = try graph.get(edge: edge("b2", "l2", in: graph).id, attribute: Attributes.Edge.color)
            #expect(color == light(BranchColors.palette[1].line))
        }
    }

    @Test func aNodeOnTheTopicIsAMainBranchThoughAnotherLeadsToItToo() throws {
        let graph = try drawn(map(more: "edge b1 -> b2;"))
        #expect(graph.fontWeight(of: Node(rawValue: "b2")) == .medium)
    }

    @Test func aViewThatHidesTheWayBackToTheTopicKeepsItInTheMiddle() throws {
        let view = "\nvview two {\n include *;\n exclude node l1;\n}\n"
        #expect(try !shown("two", of: map(more: "edge l1 -> trip;") + view).edgesRunningLeft.isEmpty)
    }

    @Test(arguments: ["", "edge l1 -> b1;", "edge l1 -> trip;"])
    func aViewWithoutTheTopicStillShowsWhichNodesAreMainBranches(more: String) throws {
        let part = try shown("rest", of: map(more: more) + "\nvview rest {\n include *;\n exclude node trip;\n}\n")
        #expect(part.fontWeight(of: Node(rawValue: "b1")) == .medium)
        #expect(part.fontWeight(of: Node(rawValue: "l1")) == .regular)
    }

    @Test func aNodeShownWithoutTheBranchItHangsOnIsAMainBranch() throws {
        let part = try shown("two", of: map() + "\nvview two {\n include *;\n exclude node b1;\n}\n")
        #expect(part.fontWeight(of: Node(rawValue: "l1")) == .medium)
        #expect(part.fontWeight(of: Node(rawValue: "l2")) == .regular)
    }

    @Test func theColoursAreNotWrittenIntoTheDocument() throws {
        let app = VGraphTestApp()
        let exported = try app.exportDocument(graph: app.parseGraph(map()))
        #expect(!exported.contains("olor"))
        #expect(!exported.contains("ranch:"))
        #expect(!exported.contains("eight"))
    }

    @Test func linesHaveTheirDarkColourInDarkMode() throws {
        let app = VGraphTestApp()
        let line = BranchColors.palette[0].line
        let light = try app.renderGraph(map(), darkMode: false).rendered.lowercased()
        let dark = try app.renderGraph(map(), darkMode: true).rendered.lowercased()
        #expect(light.contains(line.lightHex))
        #expect(dark.contains(line.darkHex.lowercased()))
        #expect(!dark.contains(line.lightHex))
    }

    private func rendered(_ source: String) throws -> String {
        try VGraphTestApp().renderGraph(source, darkMode: false).rendered
    }

    @Test(arguments: ["bothSides", "radial", "topToBottom"])
    func theTopicIsHeaviestThenItsBranches(direction: String) throws {
        let svg = try rendered(
            map(settings: "layoutDirection: \(direction);", more: "node far: Node \"Further\"; edge l1 -> far;"))
        #expect(try drawnWeight(of: "A week in Porto", in: svg) == "600")
        #expect(try drawnWeight(of: "Branch 1", in: svg) == "500")
        #expect(try drawnWeight(of: "Leaf 1", in: svg) == nil)
        #expect(try drawnWeight(of: "Further", in: svg) == nil)
    }

    @Test func theSpaceForTextIsMeasuredInItsWeight() throws {
        let graph = try drawn(map())
        for (id, text, weight) in [("trip", "A week in Porto", FontWeight.semibold), ("b1", "Branch 1", .medium)] {
            let node = Node(rawValue: id)
            let width = TextSizeEstimator.estimateWidth(text: text, font: graph.font(of: node), weight: weight)
            #expect(try graph.get(node: node, attribute: Attributes.Node.nodeTextSize).width == width)
        }
    }

    @Test func aMainBranchWithAColourOfItsOwnKeepsItsWeight() throws {
        let svg = try rendered(map(more: "node own: Node \"Own\" [backgroundColor: \"#ffee00\"]; edge trip -> own;"))
        #expect(try drawnWeight(of: "Own", in: svg) == "500")
    }

    @Test func aWeightTheAuthorGaveStays() throws {
        let svg = try rendered(map(more: "node own: Node \"Own\" [fontWeight: bold]; edge trip -> own;"))
        #expect(try drawnWeight(of: "Own", in: svg) == "700")
    }

    @Test func aLineRunsFromTheBoxIntoTheUnderline() throws {
        let graph = try drawn(map())
        for (from, to) in [("b1", "l1"), ("b3", "l3")] {
            let points = try line(from, to, in: graph).splinePoints
            let (start, end) = (try box(from, in: graph), try box(to, in: graph))
            let right = end.midX > start.midX
            #expect(abs(points[0].x - (right ? start.maxX : start.minX)) < 0.01)
            #expect(abs(points[0].y - start.midY) < 0.01)
            #expect(abs(points[points.count - 1].x - (right ? end.minX : end.maxX)) < 0.01)
            #expect(abs(points[points.count - 1].y - (end.maxY - BranchColors.outerLineWidth / 2)) < 0.01)
            #expect(points[points.count - 2].y == points[points.count - 1].y, "it arrives level")
        }
    }

    @Test func aLineGoesOnFromTheFarEndOfTheUnderline() throws {
        let graph = try drawn(map(more: "node far: Node \"Further\"; edge l1 -> far;"))
        let start = try line("l1", "far", in: graph).splinePoints[0]
        let box = try box("l1", in: graph)
        #expect(abs(start.x - box.maxX) < 0.01)
        #expect(abs(start.y - (box.maxY - BranchColors.outerLineWidth / 2)) < 0.01)
    }

    /// Graphviz centres what is in a column, which leaves short text far from its line.
    @Test func whatIsEquallyFarOutStartsAtTheSameEdge() throws {
        let graph = try drawn(
            map(
                more: """
                    node wide: Node "Something with a much longer text"; edge b1 -> wide;
                    node left: Node "Something else that is long"; edge b3 -> left;
                    """))
        #expect(abs(try box("l1", in: graph).minX - box("wide", in: graph).minX) < 0.01)
        #expect(abs(try box("l3", in: graph).maxX - box("left", in: graph).maxX) < 0.01)
    }

    /// The short branch's many leaves reach below its longer neighbour.
    @Test func aLineCrossesNoNodeOnItsWay() throws {
        let leaves = (1...7).map { "node m\($0): Node \"More \($0)\"; edge b1 -> m\($0);" }.joined(separator: "\n")
        let graph = try drawn(
            """
            vgraph t: MindMap "T" {
                node trip: Topic "T";
                node b1: Node "A"; edge trip -> b1;
                \(leaves)
                node b2: Node "A branch with a name far longer than its neighbour's"; edge trip -> b2;
                node b3: Node "Left"; edge trip -> b3;
                \((1...7).map { "node n\($0): Node \"Left \($0)\"; edge b3 -> n\($0);" }.joined(separator: "\n"))
            }
            """)
        for edge in graph.edges {
            let points = try graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData).splinePoints
            let samples = curve(points)
            for node in graph.nodes where node != edge.from && node != edge.to {
                let box = try box(node.id, in: graph)
                let hit = samples.contains { $0.x > box.minX && $0.x < box.maxX && $0.y > box.minY && $0.y < box.maxY }
                #expect(!hit, "\(edge.from.id) -> \(edge.to.id) crosses \(node.id)")
            }
        }
    }

    @Test func aLineStyleTheAuthorPickedIsLeftToGraphviz() throws {
        let graph = try drawn(map(settings: "splines: \"ortho\";"))
        let points = try line("b1", "l1", in: graph).splinePoints
        let end = try box("l1", in: graph)
        #expect(abs(points[points.count - 1].y - (end.maxY - BranchColors.outerLineWidth / 2)) > 1)
    }
}
