import TestSupport
import Testing
import VGraph

@testable import App

@Suite("A host renders a named view as JSON")
struct RenderViewJSONTests {
    let app = VGraphTestApp()

    let twoViews = """
        vgraph banking: C4 "Internet Banking" {
            node customer: Person "Customer";
            node web: Container "Web App";
            edge customer -> web;
        }

        vview context "System Context" {
            node web [fontsize: 16];
        }

        vview containers "Containers" {
            node web [fontsize: 20];
        }
        """

    let noViews = """
        vgraph banking: C4 "Internet Banking" {
            node customer: Person "Customer";
        }
        """

    @Test("Given a view, when rendered as JSON, then the view's picture and the model's report come back")
    func rendersNamedView() throws {
        let model = try app.renderGraphWrappedInJSON(twoViews)
        let view = try app.renderGraphWrappedInJSON(twoViews, view: "context")
        #expect(view != model)
        #expect(view.contains("\"quality\":"))
    }

    /// The plugins, the website and the MCP host read the picture under `svg`.
    @Test("Given a graph, when rendered as JSON, then the picture is under the key the hosts read")
    func pictureKeyIsTheWireContract() throws {
        #expect(try app.renderGraphWrappedInJSON(noViews).hasPrefix("{\"svg\":\"<svg "))
    }

    @Test("Given findings from the model and from the view, when rendered as JSON, then each says which part it is")
    func eachFindingSaysItsPart() throws {
        let json = try app.renderGraphWrappedInJSON(twoViews + "\nvview named {\n include node customer, nobody;\n}\n", view: "named")
        #expect(json.contains(#"{"part":"view","severity":"warning","message":"View \"named\" names \"nobody\", but there is no such node"}"#))
    }

    @Test("Given an unknown view, when rendered as JSON, then the error lists the views")
    func unknownView() {
        #expect(throws: VError.unknownView("nope", available: ["context", "containers"])) {
            try app.renderGraphWrappedInJSON(twoViews, view: "nope")
        }
    }
}
