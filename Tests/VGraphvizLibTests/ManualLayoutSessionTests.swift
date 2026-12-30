import App
import TestSupport
import Testing
import VGraph

/// Switching between the layouts and moving nodes in a session (ADR-0049).
@Suite("A session with a manual layout")
struct ManualLayoutSessionTests {

    typealias Session = GraphSession<NativePorts<FailingOnGraphvizMessages, NullImages>, InMemoryVersionStore, NullDocumentObserver>

    private let auto = """
        vgraph t: IBIS "Team offsite" {
            node where: Question "Where should we hold the offsite?";
            node hut: Answer "In the hut";
            node city: Answer "In the city";
            group money "Money" { node cheap: Pro "Cheap"; node grant: Pro "Grant"; }
            edge where -> hut; edge where -> city; edge hut -> cheap; edge hut -> grant;
        }

        vview together "Together" { }
        """

    private let manual = """
        vgraph t: IBIS "Team offsite" {
            layout: manual;
            node where: Question "Where should we hold the offsite?" [position: "300,0"];
            node hut: Answer "In the hut" [position: "200,130"];
            node city: Answer "In the city" [position: "420,130"];
            group money "Money" {
                node cheap: Pro "Cheap" [position: "120,260"];
                node grant: Pro "Grant" [position: "260,260"];
            }
            edge where -> hut; edge where -> city; edge hut -> cheap; edge hut -> grant;
        }

        vview together "Together" { }
        """

    private func session(_ vgl: String) throws -> Session { try VGraphTestApp().makeSession(vgl: vgl) }

    private func position(_ id: String, _ session: Session) -> VPoint? {
        session.origin.position(of: Node(rawValue: id))
    }

    private func positions(_ session: Session) -> [String: VPoint] {
        session.origin.nodes.reduce(into: [:]) { $0[$1.id] = session.origin.position(of: $1) }
    }

    private func corners(_ vgl: String) throws -> [String: VPoint] {
        let graph = try VGraphTestApp().layoutGraph(vgl)
        return graph.nodes.reduce(into: [:]) { $0[$1.id] = graph.layoutedBox(of: $1)?.origin }
    }

    private func near(_ one: VPoint?, _ other: VPoint?, within distance: Double = 1) -> Bool {
        guard let one, let other else { return false }
        return abs(one.x - other.x) <= distance && abs(one.y - other.y) <= distance
    }

    // MARK: - Switching

    @Test("Given an arranged diagram, when it is switched to manual, then every node stays where it was drawn")
    func switchingKeepsThePicture() throws {
        let s = try session(auto)
        #expect(s.layout() == .auto)
        try s.setLayout(.manual)
        #expect(s.layout() == .manual)
        let (before, after) = (try corners(auto), try corners(s.exportVGL()))
        #expect(before.count == 5)
        for (id, corner) in before {
            #expect(near(after[id], corner), "\(id)")
            #expect(near(position(id, s), corner), "\(id)")
        }
    }

    @Test("Given a folded group, when the diagram is switched to manual, then its box stays and its nodes keep a position each")
    func switchingWithAFoldedGroup() throws {
        let folded = auto.replacing("group money", with: "folded group money")
        let s = try session(folded)
        try s.setLayout(.manual)
        #expect(near(try corners(s.exportVGL())["money"], try corners(folded)["money"]))
        #expect(positions(s).count == 5)
        #expect(position("cheap", s) != position("grant", s))
    }

    @Test("Given a manual diagram, when it is switched back, then no position is left, and undo brings them back")
    func switchingBackDeletesPositions() throws {
        let s = try session(manual)
        let before = positions(s)
        try s.setLayout(.auto)
        #expect(positions(s).isEmpty)
        let text = try s.exportVGL()
        #expect(!text.contains("position") && !text.contains("layout"))
        _ = try s.undo()
        #expect(positions(s) == before)
        #expect(s.layout() == .manual)
    }

    @Test("Given a vnotation that asks for manual, when the diagram is switched to auto, then it is auto")
    func autoBeatsTheNotation() throws {
        let s = try session(
            """
            vnotation Hand extends IBIS { layout: manual }
            vgraph t: Hand "T" { node a: Question "A" [position: "0,0"]; node b: Answer "B" [position: "300,0"]; edge a -> b; }
            """)
        try s.setLayout(.auto)
        #expect(s.layout() == .auto)
        #expect(positions(s).isEmpty)
        try s.setLayout(.manual)
        #expect(s.layout() == .manual)
    }

    @Test("Given a view of a manual diagram, when it is switched, then only the view changes and every position stays")
    func aViewMayBeAuto() throws {
        let s = try session(manual)
        let before = positions(s)
        try s.selectView("together")
        #expect(s.layoutChoices() == [.auto, .manual])
        try s.setLayout(.auto)
        #expect(s.layout() == .auto)
        #expect(positions(s) == before)
        try s.selectView(nil)
        #expect(s.layout() == .manual)
        try s.selectView("together")
        try s.setLayout(.manual)
        #expect(s.layout() == .manual)
        #expect(!(try s.exportVGL()).contains("layout: auto"))
    }

    @Test("Given a view of an automatic diagram, then manual is not offered and is refused")
    func aViewCannotBeManualAlone() throws {
        let s = try session(auto)
        try s.selectView("together")
        #expect(s.layoutChoices() == [.auto])
        #expect(throws: VError.self) { try s.setLayout(.manual) }
    }

    // MARK: - Repositioning

    @Test("Given a node, when it is moved, then nothing else moves")
    func onlyTheMovedNodeMoves() throws {
        let s = try session(manual)
        let before = positions(s)
        try s.reposition(["hut"], by: VPoint(x: -50.4, y: 20.2), into: s.rootGroupId(), notationBreak: .forbidden)
        #expect(position("hut", s) == VPoint(x: 150, y: 150))
        #expect(positions(s).filter { $0.key != "hut" } == before.filter { $0.key != "hut" })
    }

    @Test("Given a group, when it is moved, also inside its own frame, then all its nodes move with it", arguments: ["money", nil])
    func aGroupTakesItsNodes(landing: String?) throws {
        let s = try session(manual)
        try s.reposition(["money"], by: VPoint(x: 10, y: 30), into: landing ?? s.rootGroupId(), notationBreak: .forbidden)
        #expect(position("cheap", s) == VPoint(x: 130, y: 290))
        #expect(position("grant", s) == VPoint(x: 270, y: 290))
        #expect(position("hut", s) == VPoint(x: 200, y: 130))
    }

    @Test("Given a node dropped in a group, then it joins the group at the spot; dropped outside, it leaves")
    func theLandingDecidesTheGroup() throws {
        let s = try session(manual)
        try s.reposition(["city"], by: VPoint(x: -100, y: 130), into: "money", notationBreak: .forbidden)
        #expect(s.origin.group(of: Node(rawValue: "city")) == Group(rawValue: "money"))
        #expect(position("city", s) == VPoint(x: 320, y: 260))
        try s.reposition(["city"], by: VPoint(x: 100, y: 0), into: s.rootGroupId(), notationBreak: .forbidden)
        #expect(s.origin.group(of: Node(rawValue: "city")) ?? .root == .root)
        #expect(position("city", s) == VPoint(x: 420, y: 260))
    }

    @Test("Given an automatic diagram or view, then nothing can be repositioned")
    func autoRefusesRepositioning() throws {
        let plain = try session(auto)
        #expect(plain.repositionDestinations(for: ["hut"], notationBreak: .forbidden).isEmpty)
        #expect(throws: VError.self) {
            try plain.reposition(["hut"], by: VPoint(x: 9, y: 9), into: plain.rootGroupId(), notationBreak: .forbidden)
        }
        let s = try session(manual)
        try s.selectView("together")
        try s.setLayout(.auto)
        #expect(s.repositionDestinations(for: ["hut"], notationBreak: .forbidden).isEmpty)
    }

    // MARK: - New nodes

    @Test("Given a manual diagram, when a node is added, then its spot is stored and is where it is drawn")
    func aNewNodeIsStored() throws {
        let s = try session(manual)
        let before = positions(s)
        let candidate = try #require(s.successorCandidates(from: "city").first)
        let added = try #require(try s.addSuccessor(from: "city", using: candidate.edgeType.id))
        #expect(near(try corners(s.exportVGL())[added], position(added, s), within: 0.1))
        #expect(positions(s).filter { $0.key != added } == before)
    }

    @Test("Given nodes typed without a position, when something else is edited, then they are stored where they were drawn")
    func typedNodesKeepTheSpotTheyWereDrawnAt() throws {
        let typed = manual.replacing("edge where -> hut;", with: "node boat: Answer \"On a boat\"; edge where -> boat; edge where -> hut;")
        let s = try session(typed)
        let drawn = try corners(typed)["boat"]
        #expect(position("boat", s) == nil)
        try s.delete("city")
        #expect(near(position("boat", s), drawn, within: 0.1))
    }

    @Test("Given an automatic diagram, when it is edited, then no position is stored")
    func autoStoresNothing() throws {
        let s = try session(auto)
        try s.delete("city")
        #expect(positions(s).isEmpty)
    }

    @Test("Given copied nodes, when they are pasted into a manual diagram, then they do not cover the copied ones")
    func pastingBesideTheOriginal() throws {
        let s = try session(manual)
        let fragment = try s.vglFragment(of: ["hut", "city"])
        for _ in 1...2 { _ = try s.paste(fragment: fragment, into: nil) }
        let all = s.origin.nodes.compactMap { s.origin.position(of: $0) }
        #expect(all.count == 9)
        #expect(Set(all.map { "\($0)" }).count == 9)
    }

    @Test("Given a node so far out that a step beside it is lost in rounding, when it is copied and pasted, then that ends", .timeLimit(.minutes(1)))
    func pastingFarOut() throws {
        let s = try session("vgraph t: IBIS \"T\" { layout: manual; node a: Question \"A\" [position: \"1e300,1e300\"]; }")
        _ = try s.paste(fragment: s.vglFragment(of: ["a"]), into: nil)
        #expect(s.origin.nodes.count == 2)
    }

    @Test("Given nodes copied from a manual diagram, when they are pasted into an automatic one, then they bring no position")
    func pastingIntoAuto() throws {
        let fragment = try session(manual).vglFragment(of: ["hut", "city"])
        let s = try session(auto)
        _ = try s.paste(fragment: fragment, into: nil)
        #expect(positions(s).isEmpty)
    }
}
