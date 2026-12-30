import EditorCore
import Testing
import VGLanguage
import VGraph

@testable import App

private func session(_ setting: String = "layout: manual;") throws -> TestSession {
    try makeTestSession(
        vgl: """
            vgraph demo: ConceptMap "Demo" {
              \(setting)
              group g1 "Cluster" {
                node a: Concept "A" [position: "0,0"];
                node c: Concept "C" [position: "0,100"];
              }
              node r: Relation "leads to" [position: "200,0"];
              node b: Concept "B" [position: "400,0"];
              edge a -> r;
            }

            vview v "V" { }
            """)
}

@Suite("The layout menu")
struct LayoutMenuTest {

    private func rows(_ s: TestSession) -> [String] {
        EditorCore.layoutMenu(in: s).map { "\($0.title) | \($0.enabled ? "enabled" : "greyed")" }
    }

    private func pick(_ layout: Layout, in s: TestSession) -> (ConversationStep, Conversation) {
        EditorCore.begin(.layout, on: layout.value, forcingChoice: false, in: s)
    }

    @Test("Given a layout, then the menu ticks it and the button names it")
    func theMenuNamesTheLayout() throws {
        #expect(rows(try session()) == ["Auto layout | enabled", "✓ Manual layout | enabled", "Layout direction… | enabled"])
        #expect(rows(try session("")) == ["✓ Auto layout | enabled", "Manual layout | enabled", "Layout direction… | enabled"])
    }

    @Test("Given a view of an automatic diagram, then Manual layout is greyed and does nothing")
    func aViewCannotBeManualAlone() throws {
        let s = try session("")
        try s.selectView("v")
        #expect(rows(s) == ["✓ Auto layout | enabled", "Manual layout | greyed", "Layout direction… | enabled"])
        #expect(pick(.manual, in: s).0 == .dismiss)
    }

    @Test("Given an automatic diagram, when Manual layout is picked, then it switches without a question")
    func switchingToManualAsksNothing() throws {
        #expect(pick(.manual, in: try session("")).0 == .perform(.setLayout(.manual)))
    }

    @Test("Given a manual diagram, when Auto layout is picked, then the editor warns first, and only a yes switches")
    func switchingBackWarns() throws {
        let s = try session()
        let (step, opened) = pick(.auto, in: s)
        guard case .ask(let prompt, let options) = step else {
            Issue.record("expected a question, got \(step)")
            return
        }
        #expect(prompt == "This deletes every node's position")
        #expect(options.map { $0.title } == ["Switch to auto layout", "Cancel"])
        #expect(EditorCore.next(after: options[0], in: opened, session: s).step == .perform(.setLayout(.auto)))
        #expect(EditorCore.next(after: options[1], in: opened, session: s).step == .dismiss)
    }

    @Test("Given a view of a manual diagram, when Auto layout is picked, then nothing is lost and nothing is asked")
    func aViewSwitchesWithoutAWarning() throws {
        let s = try session()
        try s.selectView("v")
        #expect(pick(.auto, in: s).0 == .perform(.setLayout(.auto)))
    }

    @Test("Given the layout that is on already, when it is picked, then nothing happens")
    func theSameLayoutIsNothing() throws {
        #expect(pick(.manual, in: try session()).0 == .dismiss)
    }
}

@Suite("Dragging in a manual layout")
struct DragInAManualLayoutTest {

    private func drop(_ source: String, on hit: Hit, in s: TestSession) -> Drop? {
        EditorCore.drop(.element(source), on: hit.element, moveDestination: hit.moveDestination, by: VPoint(x: 30, y: 9), in: s)
    }

    private func over(_ element: String = "", group: String = "") -> Hit {
        Hit(element: element, moveDestination: group, overDiagram: true)
    }

    private func moved(_ source: String, into group: String) -> Drop {
        .reposition(source: source, by: VPoint(x: 30, y: 9), into: group)
    }

    @Test("Given a node, when it is dropped on empty space, then it moves there and joins the group it lands in")
    func emptySpaceRepositions() throws {
        let s = try session()
        #expect(drop("b", on: over(group: s.rootGroupId()), in: s) == moved("b", into: s.rootGroupId()))
        #expect(drop("b", on: over("g1", group: "g1"), in: s) == moved("b", into: "g1"))
    }

    @Test("Given a node moved by less than its size, when it is dropped over itself, then it still moves")
    func overItselfItMoves() throws {
        let s = try session()
        #expect(drop("a", on: over("a"), in: s) == moved("a", into: "g1"))
        #expect(drop("g1", on: over("a"), in: s) == moved("g1", into: s.rootGroupId()))
    }

    @Test("Given an edge under the pointer, then it counts as the empty space around it")
    func anEdgeIsEmptySpace() throws {
        let s = try session()
        let edge = try #require(s.origin.edges.first).id.id
        #expect(drop("b", on: over(edge), in: s) == moved("b", into: s.rootGroupId()))
    }

    @Test("Given another node under the pointer, then the drop connects, as in an automatic layout")
    func aNodeConnects() throws {
        #expect(drop("b", on: over("r"), in: try session()) == .connect(from: "b", to: "r"))
    }

    @Test("Given an automatic layout, then a drop on empty space only changes the group, and one on itself nothing")
    func autoIsAsBefore() throws {
        let s = try session("")
        #expect(drop("b", on: over("g1", group: "g1"), in: s) == .move(source: "b", into: "g1"))
        #expect(drop("b", on: over("b"), in: s) == nil)
    }

    // MARK: - On the way

    private func dragging(
        _ source: String, over hit: Hit, in s: TestSession, holding selection: Selection = Selection()
    ) -> [GestureEffect] {
        func run(_ state: GestureState, _ event: GestureEvent) -> GestureStep {
            state.handling(event, holding: selection, in: s, hit: { hit }, anchor: { _ in VPoint(x: 5, y: 5) })
        }
        let pressed = run(
            GestureState(),
            .press(at: .zero, button: 0, isPrimary: true, grab: .element(source), shift: false, alt: false, holdable: false))
        return run(pressed.state, .move(to: VPoint(x: 30, y: 9), buttonsHeld: true, alt: false)).effects
    }

    @Test("Given a drag over empty space, then the outline of what is carried follows, and only a new group is washed")
    func theOutlineFollows() throws {
        let s = try session()
        let offset = VPoint(x: 30, y: 9)
        #expect(
            dragging("b", over: over(group: s.rootGroupId()), in: s) == [.washDropTarget(""), .drawCargo(["b"], by: offset)])
        #expect(dragging("b", over: over("g1", group: "g1"), in: s) == [.washDropTarget("g1"), .drawCargo(["b"], by: offset)])
        #expect(
            dragging("a", over: over(group: s.rootGroupId()), in: s, holding: Selection(["a", "b"]))
                == [.washDropTarget(""), .drawCargo(["a", "b"], by: offset)])
    }

    @Test("Given a drag over another node, then the line of a connect is drawn instead")
    func theLineIsDrawnOverANode() throws {
        #expect(
            dragging("b", over: over("r"), in: try session())
                == [.clearDropTarget, .drawLine(from: VPoint(x: 5, y: 5), to: VPoint(x: 30, y: 9), legal: true)])
    }
}
