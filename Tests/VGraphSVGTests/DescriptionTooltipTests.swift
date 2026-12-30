import TestSupport
import Testing
import VGraph

@Suite("What a description looks like in a drawing")
struct DescriptionTooltipTests {
    private func svg(_ body: String) throws -> String {
        try VGraphTestApp().renderGraph("vgraph t: C4 \"T\" { \(body) }").rendered
    }

    @Test(
        "Given a described node, when it is drawn, then pointing at it shows the description",
        arguments: [
            #"node a: Person "Customer" [description: "Has < 2 accounts"];"#,
            #"group a: SoftwareSystem "Bank" { description: "Has < 2 accounts"; node b: Container "Web"; }"#,
            #"folded group a: SoftwareSystem "Bank" { description: "Has < 2 accounts"; node b: Container "Web"; }"#,
        ])
    func shown(node: String) throws {
        #expect(try svg(node).contains("<title>Has &lt; 2 accounts</title>"))
    }

    @Test("Given a node without one, then pointing at it shows nothing")
    func nothingToShow() throws {
        #expect(try !svg(#"node a: Person "Customer";"#).contains("<title>"))
    }
}
