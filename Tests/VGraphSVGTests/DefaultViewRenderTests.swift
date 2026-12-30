import TestSupport
import Testing
import VGraph

@testable import App

@Suite("A host opens a diagram in the view it names")
struct DefaultViewRenderTests {
    let app = VGraphTestApp()

    private func document(_ setting: String) -> String {
        """
        vgraph demo: ConceptMap "Demo" {
          \(setting)
          node a: Concept "Alpha";
          node b: Concept "Beta";
        }

        vview onlyA { include node a; }
        vview onlyB { include node b; }
        """
    }

    private func nodes(_ svg: String) -> Set<String> {
        Set(attributeValues("id", in: svg).filter { $0.hasPrefix("node-") })
    }

    @Test("Given a default view, when opened, then that view is drawn")
    func followsTheDefaultView() throws {
        let opened = try app.renderAsOpened(document("defaultView: onlyA;"))
        #expect(nodes(opened.rendered) == ["node-a"])
    }

    @Test("Given no default view, when opened, then the full model is drawn")
    func fullModelWithoutOne() throws {
        #expect(nodes(try app.renderAsOpened(document("")).rendered) == ["node-a", "node-b"])
    }

    @Test("Given a default view, when another view is asked for, then that one is drawn")
    func namedViewWins() throws {
        let opened = try app.renderAsOpened(document("defaultView: onlyA;"), view: "onlyB")
        #expect(nodes(opened.rendered) == ["node-b"])
    }

    /// The MCP servers draw the full model this way, before each view.
    @Test("Given a default view, when a render names no view, then the full model is drawn")
    func fullModelStaysReachable() throws {
        let source = document("defaultView: onlyA;")
        #expect(nodes(try app.renderGraph(graph: try app.parseGraph(source), sourceVGL: source).rendered) == ["node-a", "node-b"])
        #expect(nodes(try app.renderGraphWrappedInJSON(source).replacing("\\\"", with: "\"")) == ["node-a", "node-b"])
    }
}
