// The [[Core problem]] is what a Current Reality Tree is drawn to find, so the
// report names the candidates and warns when none accounts for enough.

import Testing
import VGLanguage
import VGraph

@Suite("The core problem of a Current Reality Tree")
struct CoreProblemTests {

    private func report(_ body: String) throws -> [MessageWithSeverity] {
        let graph = try VGraphParser(logger: NoOpLogger()).parse(source: "vgraph t: CRT \"T\" {\n\(body)\n}")
        return Notations.analyzeQuality(graph: graph).messages
    }

    private func candidate(_ id: String, _ label: String, _ count: Int, of total: Int) -> MessageWithSeverity {
        MessageWithSeverity(
            message: "Core problem candidate \"\(label)\" accounts for \(count) of \(total) undesirable effects",
            severity: .info, target: .node(id))
    }

    private func noCoreProblem(among total: Int) -> MessageWithSeverity {
        MessageWithSeverity(
            message: "No root cause accounts for 70% of the \(total) undesirable effects — a link or a deeper cause may be missing",
            severity: .warning)
    }

    @Test("The root cause leading to the most undesirable effects is named, through intermediate effects")
    func namesTheRootCauseWithTheMostEffects() throws {
        let messages = try report(
            """
            node u1: UndesirableEffect "Revenue falls"; node u2: UndesirableEffect "Share falls";
            node u3: UndesirableEffect "Complaints rise";
            node ie: IntermediateEffect "Customers leave";
            node slow: Changeable "Slow development"; node staff: Changeable "Understaffed";
            edge slow -> ie; edge ie -> u1; edge ie -> u2; edge ie -> u3; edge staff -> u3;
            """)
        #expect(messages == [candidate("slow", "Slow development", 3, of: 3)])
    }

    @Test("A root cause passes at 70% of the undesirable effects and not below", arguments: [(6, true), (7, false)])
    func seventyPercentIsEnough(reached: Int, warns: Bool) throws {
        let effects = (1...10).map { "node u\($0): UndesirableEffect \"Effect \($0)\";" }
        let edges = (1...10).map { "edge \($0 <= reached ? "a" : "b") -> u\($0);" }
        let messages = try report(
            (effects + ["node a: Changeable \"A\"; node b: Changeable \"B\";"] + edges).joined(separator: "\n"))
        let named = [candidate("a", "A", reached, of: 10)]
        #expect(messages == (warns ? [noCoreProblem(among: 10)] + named : named))
    }

    @Test("Root causes tied for the most are each named, in the order they are declared")
    func namesEveryTiedRootCause() throws {
        let messages = try report(
            """
            node u1: UndesirableEffect "Revenue falls"; node u2: UndesirableEffect "Share falls";
            node late: Changeable "Late releases"; node deaf: Changeable "No feedback";
            node ie: IntermediateEffect "Product looks dated";
            edge deaf -> ie; edge late -> ie; edge ie -> u1; edge ie -> u2;
            """)
        #expect(messages == [candidate("late", "Late releases", 2, of: 2), candidate("deaf", "No feedback", 2, of: 2)])
    }

    @Test("A Given is no candidate, however many undesirable effects it leads to")
    func aGivenIsNoCandidate() throws {
        let messages = try report(
            """
            node u1: UndesirableEffect "Prices fall"; node u2: UndesirableEffect "Margins shrink";
            node market: Given "The market is competitive"; node tool: Changeable "Old tooling";
            edge market -> u1; edge market -> u2; edge tool -> u2;
            """)
        #expect(messages == [noCoreProblem(among: 2), candidate("tool", "Old tooling", 1, of: 2)])
    }

    @Test("With only Givens beneath the undesirable effects there is no candidate to name")
    func onlyGivensBeneath() throws {
        let messages = try report(
            """
            node u1: UndesirableEffect "Prices fall"; node market: Given "The market is competitive";
            edge market -> u1;
            """)
        #expect(messages == [noCoreProblem(among: 1)])
    }

    @Test("An undesirable effect with no cause beneath it is a root cause and accounts for itself")
    func anUndesirableRootCountsItself() throws {
        let messages = try report(
            """
            node policy: UndesirableEffect "Local efficiency is rewarded";
            node u1: UndesirableEffect "Inventory piles up"; node u2: UndesirableEffect "Lead times grow";
            edge policy -> u1; edge policy -> u2;
            """)
        #expect(messages == [candidate("policy", "Local efficiency is rewarded", 3, of: 3)])
    }

    @Test("A root cause leads on through an AND junctor and around a loop")
    func leadsThroughJunctorsAndLoops() throws {
        let messages = try report(
            """
            node u1: UndesirableEffect "Morale drops"; node u2: UndesirableEffect "People quit";
            node market: Given "Hiring is hard"; node load: Changeable "Too much work in progress";
            node and1: AndJunctor;
            node stress: IntermediateEffect "Stress rises"; node errors: IntermediateEffect "Errors rise";
            edge load -> and1; edge market -> and1; edge and1 -> stress;
            edge stress -> errors; edge errors -> stress; edge errors -> u1; edge u1 -> u2;
            """)
        #expect(messages == [candidate("load", "Too much work in progress", 2, of: 2)])
    }

    @Test("A tree without undesirable effects has no core problem to find")
    func noUndesirableEffects() throws {
        let messages = try report(
            """
            node tool: Changeable "Old tooling"; node ie: IntermediateEffect "Builds are slow";
            edge tool -> ie;
            """)
        #expect(messages.isEmpty)
    }
}
