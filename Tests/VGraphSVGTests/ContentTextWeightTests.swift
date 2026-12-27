import Foundation
import TestSupport
import Testing

/// What a node says is medium; what only connects nodes is regular (Style Guide, "Node content").
struct ContentTextWeightTests {

    private func isMedium(_ text: String, in source: String) throws -> Bool {
        let svg = try VGraphTestApp().renderGraph(source, darkMode: false).rendered
        let tag = try #require(svg.components(separatedBy: "<text").first { $0.contains(">\(text)</text>") })
        return tag.contains(#"font-weight="500""#)
    }

    @Test func conceptsAreMediumAndTheRelationBetweenThemIsNot() throws {
        let map = """
            vgraph m: ConceptMap "Baking" {
                node b: Concept "Bread"; node f: EmphasizedConcept "Flour"; node r: Relation "needs";
                edge b -> r; edge r -> f;
            }
            """
        #expect(try isMedium("Bread", in: map))
        #expect(try isMedium("Flour", in: map))
        #expect(try !isMedium("needs", in: map))
    }

    @Test func aStockIsMedium() throws {
        #expect(try isMedium("Births", in: "vgraph c: CLD \"Population\" { node b: Stock \"Births\"; }"))
    }
}
