import Testing
import VGraph
import VGraphvizLib

@Suite("Labels Graphviz sizes")
struct LabelWidthTests {

    private func titleWidth(_ text: String, font: String) throws -> Double {
        let dot = "digraph { label=\"\(text)\"; fontname=\"\(font)\"; fontsize=20; a }"
        let layout = try GraphvizLibLayoutEngine().computeLayout(dot: dot, engine: "dot")
        return try #require(layout.rootLayout?.labelSize).width
    }

    @Test(
        "Given a label in a family VGraph knows, when it is laid out, then it is as wide as VGraph says",
        arguments: FontFamily.allCases, ["Quarterly review", "口座残高", "Größe", "🚀 launch"])
    func aLabelIsAsWideAsVGraphSays(family: FontFamily, text: String) throws {
        let expected = TextSizeEstimator.estimateWidth(text: text, font: VFont(family: family, size: 20))
        let width = try titleWidth(text, font: family.rawValue)
        #expect(abs(width - expected) < 0.01)
    }

    @Test("Given a family VGraph does not know, when a label is laid out, then Graphviz measures it")
    func anUnknownFamilyIsLeftToGraphviz() throws {
        #expect(try titleWidth("Quarterly review", font: "Times-Roman") > 0)
    }
}
