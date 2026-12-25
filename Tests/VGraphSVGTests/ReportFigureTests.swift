import App
import TestSupport
import Testing

@testable import VGraph

private func loop(_ title: String) -> String {
    """
    vgraph g: CLD "\(title)" {
        node a: Variable "Alpha"; node b: Variable "Beta"; node c: Variable "Gamma";
        edge a -> b; edge b -> c; edge c -> a;
    }
    vview styled { node a [fontsize: 40]; }
    vview narrowed [derivedEdges: false] { exclude node b; }
    vview derived { exclude node b; }
    """
}

private func report(_ graphs: [VGraph]) -> Report {
    Report(title: "R", blocks: graphs.enumerated().map { .figure(Report.Figure(caption: "Figure \($0.offset)", graph: $0.element)) })
}

struct ReportFigureTests {
    let app = VGraphTestApp()

    @Test("A figure looks like the view it was made from", arguments: [nil, "styled", "narrowed", "derived"] as [String?])
    func figureKeepsItsView(_ view: String?) throws {
        let graph = try app.parseGraph(loop(""))
        let picture = try app.write(report([graph.displaying(view: view)])) { "\($0).svg" }.pictures[0].rendered
        let expected = try app.renderGraph(graph: graph, sourceVGL: "", view: view).drawing.render()
        #expect(picture == expected)
    }

    @Test func theViewsDiffer() throws {
        let graph = try app.parseGraph(loop(""))
        let drawn = try [nil, "styled", "narrowed", "derived"].map { try app.renderGraph(graph: graph, sourceVGL: "", view: $0).rendered }
        #expect(Set(drawn).count == 4)
    }

    @Test func theDiagramsTitleIsLeftOut() throws {
        let graph = try app.parseGraph(loop("Unwanted"))
        for view in [nil, "styled"] {
            let picture = try app.write(report([graph.displaying(view: view)])) { "\($0).svg" }.pictures[0].rendered
            #expect(picture.contains("Alpha"))
            #expect(!picture.contains("Unwanted"))
        }
    }

    @Test func picturesAreNamedInReadingOrder() throws {
        let one = try app.parseGraph(#"vgraph g: IBIS "" { node q: Question "One"; }"#)
        let two = try app.parseGraph(#"vgraph g: IBIS "" { node q: Question "Two"; }"#)
        let nested = Report(title: "R", blocks: [.section("S", report([one]).blocks), .figure(Report.Figure(caption: "Last", graph: two))])
        let written = try app.write(nested) { "p\($0).svg" }
        #expect(written.text == "# R\n\n## S\n\n![Figure 0](<p1.svg>)\n\n![Last](<p2.svg>)\n")
        #expect(written.pictures.map { $0.name } == ["p1.svg", "p2.svg"])
        #expect(written.pictures[0].rendered.contains("One") && written.pictures[1].rendered.contains("Two"))
    }
}
