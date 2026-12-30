import Foundation
import Testing

@testable import App
@testable import VGLanguage
@testable import VGraph

/// A document with a `vnotation` that uses every part of the block, through
/// parse, export and reparse. No repo fixture has one.
@Suite("A vnotation document")
struct VNotationDocumentTest {
    static let source = """
        vnotation Mine extends IBIS {
        	layoutDirection: leftToRight

        	icon flame [viewBox: "0 0 24 24", path: "M12 2L4 22h16z"]

        	node type: Question [backgroundColor: "#ffeeaa"]
        	node type: Extra [nodeStyle: withCategory, backgroundColor: "#884499", category: "E"]

        	edge type: extra_raises  from: Extra  to: Question [color: "#ff0000", style: dashed]

        	qualityCheck: treeStructure
        	transform: identity
        }

        vgraph g: Mine "G" {
        	splines: ortho

        	node q: Question "Q"
        	node x: Extra "X"
        	edge x -> q
        }
        """

    private func parse(_ source: String) throws -> VGraph {
        try VGraphParser(logger: NoOpLogger()).parse(source: source)
    }

    private func roundTripped() throws -> (VGraph, VGraph) {
        let first = try parse(Self.source)
        return (first, try parse(VGLExporter().export(graph: first)))
    }

    @Test("Given a vnotation document, when exported and reparsed, then the export does not change")
    func exportIsStable() throws {
        let first = try VGLExporter().export(graph: parse(Self.source))
        let second = try VGLExporter().export(graph: parse(first))
        #expect(first == second)
    }

    /// IBIS got its own Decision after documents had declared one; they leave the
    /// types of their edges out.
    @Test("Given a document that declares a type IBIS also has, when an edge names no type, then the document's own is meant")
    func theDocumentsOwnEdgeTypeIsMeant() throws {
        let graph = try parse(
            """
            vnotation Mine extends IBIS {
            	node type: Decision [nodeStyle: withCategory, backgroundColor: "#f2c14e", category: "Decision"]
            	edge type: questionToDecision  from: Question  to: Decision
            }

            vgraph g: Mine "G" {
            	node q: Question "Q";
            	node d: Decision "D";
            	node e: Decision "E";
            	edge q -> d;
            	edge q -> e: decided_by;
            }
            """)
        func types(_ graph: VGraph) throws -> [String] { try graph.edges.map { try graph.edgeType(for: $0).id.id } }

        #expect(try types(graph) == ["questionToDecision", "decided_by"])
        let exported = try VGLExporter().export(graph: graph)
        #expect(exported.contains("edge q -> d\n"))
        #expect(try types(parse(exported)) == ["questionToDecision", "decided_by"])
    }

    @Test("Given a vnotation document, when it round-trips, then every element resolves as before")
    func elementsResolveAsBefore() throws {
        let (before, after) = try roundTripped()
        for node in before.nodes {
            #expect(try before.attributes(node: node) == after.attributes(node: node), "\(node)")
        }
        let edge = try #require(before.edges.first).id
        let edgeAfter = try #require(after.edges.first).id
        #expect(try before.attributes(edge: edge) == after.attributes(edge: edgeAfter))
        #expect(before.graphAttributes() == after.graphAttributes())
    }

    @Test("Given a vnotation document, when it round-trips, then its types and definition are kept")
    func typesAndDefinitionAreKept() throws {
        let (before, after) = try roundTripped()
        for type in before.nodeTypes {
            #expect(before.attributes(nodeType: type) == after.attributes(nodeType: type), "\(type)")
        }
        for type in before.edgeTypes {
            #expect(before.attributes(edgeType: type.id) == after.attributes(edgeType: type.id), "\(type.id)")
        }
        #expect(before.notationDefinition == after.notationDefinition)
    }

    @Test("Given a vnotation document, when parsed, then each value is in the layer that wrote it")
    func eachValueIsInItsLayer() throws {
        let graph = try parse(Self.source)
        let question = ItemKey(.nodeType, "Question")
        let overridden = try graph.attributes(in: .vnotation, of: question)[Attributes.Node.backgroundColor.id]
        let original = try graph.attributes(in: .builtin, of: question)[Attributes.Node.backgroundColor.id]
        #expect(overridden != nil)
        #expect(original != overridden, "The override must not leak into the built-in layer")
        #expect(try !graph.attributes(in: .vnotation, of: ItemKey(.nodeType, "Extra")).isEmpty)
        #expect(try graph.attributes(in: .vnotation, of: .root)[Attributes.Group.layoutDirection.id] != nil)
        #expect(try graph.attributes(in: .model, of: .root)[Attributes.Group.splines.id] == "ortho")
    }

    @Test("Given a vnotation document, when rendered, then every element is drawn")
    func itRenders() throws {
        let app = VGraphApplication(ports: NativePorts(logger: NoOpLogger()))
        let rendered = try app.renderGraph(Self.source).rendered
        // The picture carries the document's text; what is drawn is the rest.
        let svg = rendered.replacingOccurrences(of: try #require(app.recognize(rendered).vgl), with: "")
        #expect(svg.contains("node-q"))
        #expect(svg.contains("node-x"))
        #expect(svg.contains("edge-"))
        #expect(svg.contains("#ff0000"), "The vnotation's edge type colour reaches the picture")
    }

    /// The store keeps them in a dictionary, whose order changes from process
    /// to process, so the export must not follow it.
    @Test("Given a vnotation with several diagram values, when exported, then they are in key order")
    func diagramValuesAreInKeyOrder() throws {
        let exported = try VGLExporter().export(
            graph: parse(
                """
                vnotation Mine extends IBIS {
                	splines: ortho
                	sep: "+20"
                	layoutDirection: leftToRight
                	overlap: scale
                }

                vgraph g: Mine "G" {
                	node q: Question "Q"
                }
                """))
        let block = exported.split(separator: "\n").dropFirst().prefix(4).map { String($0) }
        #expect(block == ["\tlayoutDirection: leftToRight", "\toverlap: scale", "\tsep: \"+20\"", "\tsplines: ortho"])
    }
}
