import TestSupport
import Testing

/// What a node says is medium; what only connects nodes is regular (Style Guide, "Node content").
struct ContentTextWeightTests {

    private func rendered(_ source: String) throws -> String {
        try VGraphTestApp().renderGraph(source, darkMode: false).rendered
    }

    @Test func conceptsAreMediumAndTheRelationBetweenThemIsNot() throws {
        let map = try rendered(
            """
            vgraph m: ConceptMap "Baking" {
                node b: Concept "Bread"; node f: EmphasizedConcept "Flour"; node r: Relation "needs";
                edge b -> r; edge r -> f;
            }
            """)
        #expect(try drawnWeight(of: "Bread", in: map) == "500")
        #expect(try drawnWeight(of: "Flour", in: map) == "500")
        #expect(try drawnWeight(of: "needs", in: map) == nil)
    }

    @Test func aStockIsMedium() throws {
        let diagram = try rendered("vgraph c: CLD \"Population\" { node b: Stock \"Births\"; }")
        #expect(try drawnWeight(of: "Births", in: diagram) == "500")
    }
}
