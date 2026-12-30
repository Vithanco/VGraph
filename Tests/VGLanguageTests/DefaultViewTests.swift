import Testing

@testable import VGLanguage
@testable import VGraph

private func document(_ setting: String) -> String {
    """
    vgraph demo: ConceptMap "Demo" {
    \t\(setting)
    \tnode a: Concept "A"
    }

    vview context {
    }

    vview containers {
    }
    """
}

private func parse(_ source: String) throws(VError) -> VGraph {
    try VGraphParser(logger: NoOpLogger()).parse(source: source)
}

@Suite("The default view a diagram names")
struct DefaultViewTests {

    @Test("Given defaultView names a view, when saved and read again, then it is still the default view")
    func roundTrips() throws {
        let exported = try VGLExporter().export(graph: try parse(document("defaultView: context")))
        #expect(exported.contains("\tdefaultView: context\n"))
        #expect(try parse(exported).defaultView == "context")
    }

    @Test("Given no defaultView, then the full model is the default and nothing is written")
    func fullModelByDefault() throws {
        let graph = try parse(document(""))
        #expect(graph.defaultView == nil)
        #expect(!(try VGLExporter().export(graph: graph)).contains("defaultView"))
    }

    @Test("Given defaultView names no view, then the document is refused and its views are listed")
    func unknownName() {
        #expect(throws: VError.unknownView("contxt", available: ["context", "containers"])) {
            try parse(document("defaultView: contxt"))
        }
    }

    @Test("Given defaultView in a document without views, then it is refused")
    func noViewsAtAll() {
        #expect(throws: VError.unknownView("context", available: [])) {
            try parse(#"vgraph demo: ConceptMap "Demo" { defaultView: context }"#)
        }
    }

    @Test("Given defaultView on a group or in a view, then it is refused: only the diagram has one")
    func onlyOnTheDiagram() {
        let notOnAGroup = VError.attributeNotAdmitted(
            Attributes.Group.defaultView.id, key: ItemKey(.group, "g"), layer: .model)
        #expect(throws: notOnAGroup) {
            try parse(#"vgraph demo: ConceptMap "Demo" { group g "G" { defaultView: context; node b: Concept "B" } }"#)
        }
        #expect(throws: VError.parsingError("'defaultView' is not a presentation attribute; a view sets presentation only")) {
            try parse(#"vgraph demo: ConceptMap "Demo" { } vview containers [defaultView: context] { }"#)
        }
    }

    @Test("Given defaultView in a vnotation, then it is refused: a notation cannot know a document's views")
    func notInANotation() {
        let refusal = "'defaultView' belongs in the vgraph block: a notation cannot know a document's views"
        #expect(throws: VError.parsingError(refusal)) {
            try parse(#"vnotation Mine extends ConceptMap { defaultView: context } vgraph demo: Mine "Demo" { }"#)
        }
    }

    @Test("Given defaultView names no view, when highlighted, then unknown types are still marked")
    func highlightingSurvivesAWrongName() {
        let html = VGraphParser(logger: NoOpLogger()).semanticHighlightHTML(
            source: #"vgraph demo: ConceptMap "Demo" { defaultView: contxt; node a: Conzept "A" }"#)
        #expect(html.contains(#"<span class="vg-error">Conzept</span>"#))
    }
}
