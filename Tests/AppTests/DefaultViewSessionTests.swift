import EditorCore
import Testing
import VGLanguage
import VGraph

@testable import App

private func document(_ setting: String) -> String {
    """
    vgraph demo: ConceptMap "Demo" {
      \(setting)
      node a: Concept "A";
    }

    vview context "System Context" {
    }

    vview containers "Containers" {
    }
    """
}

@Suite("The editor opens a document in the view it names")
struct DefaultViewSessionTests {

    @Test("Given a default view, when the document is opened, then that view is shown and picked")
    func opensInIt() throws {
        let s = try makeTestSession(vgl: document("defaultView: context;"))
        #expect(s.activeView() == "context")
        #expect(EditorCore.viewOptions(in: s).filter { $0.isSelected }.map { $0.title } == ["System Context"])
    }

    @Test("Given an open document, when another is loaded, then the new one's default view is shown")
    func replacing() throws {
        let s = try makeTestSession(vgl: document("defaultView: context;"))
        try s.replaceDocument(vgl: document("defaultView: containers;"))
        #expect(s.activeView() == "containers")
    }

    @Test("Given a default view, when the reader picks the full model, then it is shown and the document keeps its default")
    func pickingWritesNothing() throws {
        let s = try makeTestSession(vgl: document("defaultView: context;"))
        let before = try s.exportVGL()
        try s.selectView(nil)
        #expect(s.activeView() == nil)
        #expect(try s.exportVGL() == before)
    }

    @Test("Given the default view, when it is deleted, then the document names none and the full model is shown")
    func deletingIt() throws {
        let s = try makeTestSession(vgl: document("defaultView: context;"))
        try s.deleteView("context")
        #expect(!(try s.exportVGL()).contains("defaultView"))
        #expect(s.activeView() == nil)
        try s.undo()
        #expect(try s.exportVGL().contains("defaultView: context"))
    }

    @Test("Given another view is shown, when it is deleted, then the default view takes over and stays named")
    func deletingAnother() throws {
        let s = try makeTestSession(vgl: document("defaultView: context;"))
        try s.selectView("containers")
        try s.deleteView("containers")
        #expect(try s.exportVGL().contains("defaultView: context"))
        #expect(s.activeView() == "context")
    }
}
