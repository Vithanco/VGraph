import EditorCore
import Foundation
import Testing
import VGraph

@testable import App

/// ADR-0042.
struct BackLinkCommandTest {

    private func session() throws -> TestSession {
        try makeTestSession(
            vgl: """
                vgraph t: CRT "Demo" {
                  node x: Changeable "X";
                  node a: IntermediateEffect "A";
                  node b: UndesirableEffect "B";
                  edge x -> a;
                  edge a -> b;
                  edge b -> a;
                }
                """)
    }

    private func edge(_ from: String, _ to: String, in session: TestSession) throws -> String {
        try #require(session.origin.edges.first { $0.from.id == from && $0.to.id == to }).id.id
    }

    private func backLinkRows(_ id: String, in session: TestSession) -> [String] {
        EditorCore.menu(for: id, in: session).filter { $0.id == .toggleBackLink }.map { $0.title }
    }

    @Test func onlyALinkOnALoopOffersIt() throws {
        let session = try session()
        #expect(try backLinkRows(edge("a", "b", in: session), in: session) == ["Make this the back link"])
        #expect(try backLinkRows(edge("x", "a", in: session), in: session) == [])
    }

    @Test func aChosenLinkOffersTheWayBack() throws {
        let session = try session()
        let id = try edge("a", "b", in: session)
        try session.toggleBackLink(id)
        #expect(backLinkRows(id, in: session) == ["Let Vithanco choose the back link"])
        try session.toggleBackLink(id)
        #expect(backLinkRows(id, in: session) == ["Make this the back link"])
        #expect(try !session.exportVGL().contains("backLink"))
    }

    @Test func theChoiceMovesAndOneUndoTakesItBack() throws {
        let session = try session()
        try session.toggleBackLink(edge("a", "b", in: session))
        let before = try session.exportVGL()
        #expect(before.contains("backLink: true"))
        try session.toggleBackLink(edge("b", "a", in: session))
        let after = try session.exportVGL()
        #expect(after.components(separatedBy: "backLink: true").count == 2)
        #expect(after != before)
        #expect(try session.undo() == before)
    }

    @Test func inAViewItIsTheViewsChoice() throws {
        let session = try session()
        let id = try edge("a", "b", in: session)
        try session.createView(label: "Story")
        try session.toggleBackLink(id)
        #expect(session.isChosenBackLink(id))
        #expect(try session.exportVGL().contains("edge a -> b [backLink: true]"))
        try session.selectView(nil)
        #expect(!session.isChosenBackLink(id))
    }

    /// A tree's markers sit on back links, not on loops one could pick among.
    @Test func theMarkersAreOnOrOff() throws {
        let session = try session()
        #expect(session.loopMarkerChoices() == [.all, .none])
        #expect(throws: VError.self) { try session.setLoopMarkers(.independent) }
        try session.setLoopMarkers(.none)
        #expect(session.loopMarkers() == LoopMarkers.none)
    }

    @Test func aMetagraphOffersNeither() throws {
        let session = try makeTestSession(vgl: "metagraph CRT")
        #expect(session.loopMarkerChoices().isEmpty)
        #expect(session.origin.edges.flatMap { backLinkRows($0.id.id, in: session) } == [])
    }
}
