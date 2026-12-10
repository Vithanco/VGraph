import App
import TestSupport
import Testing
import VGraph

@testable import VGraphvizLib

struct GraphvizMessagesTests {

    @Test("Given DOT Graphviz cannot read, when it is laid out, then the error says where and why")
    func aParseErrorSaysWhy() {
        #expect(throws: VError.externalError("Failed to parse DOT source: syntax error in line 2 near ';'")) {
            try GraphvizLibLayoutEngine().computeLayout(dot: "digraph {\n a -> ;\n}", engine: "dot")
        }
    }

    @Test("Given an engine Graphviz does not have, when a diagram is laid out, then the error names it")
    func anUnknownEngineIsNamed() {
        let expected =
            "Unknown layout engine \"blob\". Use one of: dot, neato, fdp, nop, nop2, twopi, circo, osage, patchwork, sfdp"
        #expect(throws: VError.externalError(expected)) {
            try GraphvizLibLayoutEngine().computeLayout(dot: "digraph { a }", engine: "blob")
        }
    }

    @Test("Given DOT Graphviz has doubts about, when it is laid out, then each warning is logged and the layout stands")
    func warningsAreLogged() throws {
        let capture = LogCapture()
        let layout = try GraphvizLibLayoutEngine(logger: CaptureLogger(capture))
            .computeLayout(dot: "digraph { a [shape=blob]; }", engine: "dot")
        #expect(layout.nodePositions["a"] != nil)
        #expect(capture.lines == ["WARN: [Graphviz] using box for unknown shape blob"])
    }

    @Test("Given a test that lays out a diagram, when Graphviz warns, then the test fails")
    func theTestAppFailsOnAWarning() throws {
        try withKnownIssue {
            _ = try VGraphTestApp().layoutGraph(
                "vgraph g: ConceptMap { splines: blob; node a: Concept \"A\"; }")
        } matching: { issue in
            issue.comments.contains { $0.rawValue.contains("Unknown \"splines\" value") }
        }
    }
}
