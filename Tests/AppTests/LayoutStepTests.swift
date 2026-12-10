////  Behavioural rules of the pre-layout steps that were previously only
////  asserted in code comments: the empty-label guard in `applyTextWrapping`
////  and the circle → square rule in `calculateNodeDimensions`.
////

import Testing

@testable import App
@testable import VGraph

struct LayoutStepTests {

    /// Builds a one-node graph with the given label and node style. The shape is
    /// derived from the style by the pipeline (`extractNodeShape`), as in production —
    /// the tests never hand-set the shape attribute.
    private func makeGraph(label: String, nodeStyle: NodeStyle = .bareText) throws -> (VGraph, Node) {
        var graph = VGraph()
        let nodeType = NodeType(rawValue: "TestNode")
        graph = try graph.adding(nodeType: nodeType)
        graph = try graph.setting(nodeType: nodeType, attribute: Attributes.Node.nodeStyle(nodeStyle))

        let node = Node(rawValue: "n")
        graph = try graph.adding(node: node, type: nodeType)
        graph = try graph.setting(node: node, attribute: Attributes.Node.label(label))
        graph = try graph.setting(node: node, attribute: Attributes.Node.fontsize(14))
        return (graph, node)
    }

    /// Runs the sizing steps in pipeline order and returns the node's computed size.
    private func dimensions(of node: Node, in graph: VGraph) throws -> VSize {
        var result = try DisplayPipeline.assembleNodeStyles(graph)
        result = try DisplayPipeline.applyTextWrapping(result)
        result = try DisplayPipeline.calculateNodeTextDimensions(result)
        result = try DisplayPipeline.extractNodeShape(result)
        result = try DisplayPipeline.calculateNodeDimensions(result)
        return try result.get(node: node, attribute: Attributes.Node.layoutedSize)
    }

    // MARK: - applyTextWrapping

    @Test func emptyLabelWrapsToNoLines() throws {
        let (graph, node) = try makeGraph(label: "")

        let wrapped = try DisplayPipeline.applyTextWrapping(graph)

        let lines = try wrapped.get(node: node, attribute: Attributes.Node.wrappedText)
        #expect(lines.isEmpty)
    }

    @Test func nonEmptyLabelWrapsToAtLeastOneLine() throws {
        let (graph, node) = try makeGraph(label: "Hello")

        let wrapped = try DisplayPipeline.applyTextWrapping(graph)

        let lines = try wrapped.get(node: node, attribute: Attributes.Node.wrappedText)
        #expect(!lines.isEmpty)
    }

    // MARK: - applyTextWrapping, edge labels

    private func wrappedEdgeLabel(_ label: String, _ attributes: [Attribute] = []) throws -> [String] {
        let type = NodeType("T")
        let link = EdgeType(string: "link", from: "T", to: "T")
        let edge = Edge(string: "e", from: "a", to: "b")
        var graph = try VGraph()
            .adding(nodeType: type).adding(edgeType: link)
            .adding(node: Node("a"), type: type).adding(node: Node("b"), type: type)
            .adding(edge: edge, edgeType: link)
            .setting(edge: edge.id, attribute: Attributes.Edge.label(label))
        for attribute in attributes { graph = try graph.setting(edge: edge.id, attribute: attribute) }
        return try DisplayPipeline.applyTextWrapping(graph).get(edge: edge.id, attribute: Attributes.Edge.wrappedText)
    }

    @Test("Given a short edge label, then it stays on one line")
    func shortEdgeLabelStaysOnOneLine() throws {
        #expect(try wrappedEdgeLabel("led to") == ["led to"])
    }

    @Test("Given one text on a node and on an edge in one font, then both break at the same places")
    func edgeLabelBreaksWhereANodeLabelDoes() throws {
        let text = "Views account balances and makes payments using"
        let (graph, node) = try makeGraph(label: text)
        let onNode = try DisplayPipeline.applyTextWrapping(graph).get(node: node, attribute: Attributes.Node.wrappedText)

        #expect(try wrappedEdgeLabel(text, [Attributes.Edge.fontsize(14)]) == onNode)
        #expect(try wrappedEdgeLabel(text) == ["Views account balances", "and makes payments using"])
    }

    @Test("Given an edge label that just fits in DM Sans, when its font is wider or larger, then it breaks")
    func edgeLabelBreaksByTheWidthOfItsFont() throws {
        let text = "Requests statements from"
        #expect(try wrappedEdgeLabel(text) == [text])
        #expect(try wrappedEdgeLabel(text, [Attributes.Edge.fontname(.courier)]).count > 1)
        #expect(try wrappedEdgeLabel(text, [Attributes.Edge.fontsize(14)]).count > 1)
    }

    // MARK: - calculateNodeDimensions

    // A single-line label that is naturally wider than tall, so a square result
    // can only come from the circle rule, not from the input shape.
    private static let wideLabel = "Hello World"

    @Test func circleStyleForcesSquareDimensions() throws {
        let (graph, node) = try makeGraph(label: Self.wideLabel, nodeStyle: .circle)

        let size = try dimensions(of: node, in: graph)
        #expect(size.width > 0)
        #expect(size.width == size.height)
    }

    @Test func boxStyleKeepsWideLabelWiderThanTall() throws {
        // The same label as a plain box stays wider than tall, confirming the square
        // result above is the circle branch and not an artefact of the input.
        let (graph, node) = try makeGraph(label: Self.wideLabel, nodeStyle: .bareText)

        let size = try dimensions(of: node, in: graph)
        #expect(size.width > size.height)
    }

    // MARK: - pipeline contract

    @Test func sizingStepWithUnmetPrerequisiteThrows() throws {
        // calculateNodeDimensions on a fresh graph — none of its prerequisites ran.
        let (graph, _) = try makeGraph(label: "x")
        #expect(
            throws: VError.pipelineContractViolated(
                step: "calculateNodeDimensions",
                missing: ["assembleNodeStyles", "calculateNodeTextDimensions", "extractNodeShape"])
        ) {
            try DisplayPipeline.calculateNodeDimensions(graph)
        }
    }
}
