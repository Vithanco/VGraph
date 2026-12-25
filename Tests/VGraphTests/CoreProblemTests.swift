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

    @Test("A root cause leads on through an AND junctor and around a loop that needs it")
    func leadsThroughJunctorsAndLoops() throws {
        let messages = try report(
            """
            node u1: UndesirableEffect "Morale drops"; node u2: UndesirableEffect "People quit";
            node load: Changeable "Too much work in progress"; node and1: AndJunctor;
            node stress: IntermediateEffect "Stress rises"; node errors: IntermediateEffect "Errors rise";
            edge load -> and1; edge errors -> and1; edge and1 -> stress;
            edge stress -> errors; edge errors -> u1; edge u1 -> u2;
            """)
        #expect(
            messages == [
                candidate("load", "Too much work in progress", 2, of: 2),
                about("The loop through \"Stress rises\", \"Errors rise\" stops without \"Too much work in progress\""),
            ])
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

    // MARK: - Loops (ADR-0046)

    private func about(_ message: String) -> MessageWithSeverity { MessageWithSeverity(message: message, severity: .info) }

    private func loopCandidate(_ names: String, _ count: Int, of total: Int) -> MessageWithSeverity {
        about("Core problem candidate: the self-sustaining loop through \(names) accounts for \(count) of \(total) undesirable effects")
    }

    @Test("A loop that nothing leads into is the core problem, named in its own order")
    func aLoopAloneIsTheCoreProblem() throws {
        let messages = try report(
            """
            node c: UndesirableEffect "C"; node b: IntermediateEffect "B"; node a: IntermediateEffect "A";
            edge a -> b; edge b -> c; edge c -> a;
            """)
        #expect(messages == [loopCandidate("\"C\", \"A\", \"B\"", 1, of: 1)])
    }

    @Test("A cause that enters a loop without an AND only feeds it, and gets no credit for what lies beyond")
    func aFeedingCauseGetsNoCredit() throws {
        let messages = try report(
            """
            node x: Changeable "X"; node a: IntermediateEffect "A"; node b: UndesirableEffect "B";
            node far: UndesirableEffect "Far"; node own: UndesirableEffect "Own";
            edge x -> a; edge a -> b; edge b -> a; edge b -> far; edge x -> own;
            """)
        #expect(
            messages == [
                noCoreProblem(among: 3), loopCandidate("\"A\", \"B\"", 2, of: 3),
                about("\"X\" feeds the self-sustaining loop through \"A\", \"B\", which goes on without it"),
            ])
    }

    @Test("A cause keeps the credit for an effect it also reaches past the loop")
    func aWayRoundTheLoopCounts() throws {
        let messages = try report(
            """
            node x: Changeable "X"; node a: IntermediateEffect "A"; node b: IntermediateEffect "B";
            node far: UndesirableEffect "Far";
            edge x -> a; edge a -> b; edge b -> a; edge b -> far; edge x -> far;
            """)
        #expect(messages.contains(candidate("x", "X", 1, of: 1)))
        #expect(messages.contains(loopCandidate("\"A\", \"B\"", 1, of: 1)))
    }

    @Test("An AND with a Given keeps a loop going, since nobody can take the Given away")
    func aGivenDoesNotStopALoop() throws {
        let messages = try report(
            """
            node g: Given "G"; node both: AndJunctor;
            node a: IntermediateEffect "A"; node b: UndesirableEffect "B";
            edge g -> both; edge b -> both; edge both -> a; edge a -> b;
            """)
        #expect(messages == [loopCandidate("\"A\", \"B\"", 1, of: 1)])
    }

    @Test("A dependent loop names every cause that stops it alone")
    func eachCauseThatStopsALoopIsNamed() throws {
        let messages = try report(
            """
            node x: Changeable "X"; node y: Changeable "Y"; node all: AndJunctor;
            node a: IntermediateEffect "A"; node b: UndesirableEffect "B";
            edge x -> all; edge y -> all; edge b -> all; edge all -> a; edge a -> b;
            """)
        #expect(messages.contains(about("The loop through \"A\", \"B\" stops without \"X\" or without \"Y\"")))
        #expect(!messages.contains { $0.message.contains("self-sustaining") })
    }

    @Test("When either of two causes keeps a loop going, several have to go")
    func severalCausesHaveToGo() throws {
        let messages = try report(
            """
            node x: Changeable "X"; node y: Changeable "Y"; node either: IntermediateEffect "Either";
            node both: AndJunctor; node a: IntermediateEffect "A"; node b: UndesirableEffect "B";
            edge x -> either; edge y -> either; edge either -> both; edge b -> both; edge both -> a; edge a -> b;
            """)
        #expect(messages.contains(about("The loop through \"A\", \"B\" stops only when several root causes go")))
    }

    @Test("Self-sustaining loops that share a node are one, and a dependent loop does not enlarge it")
    func loopsSharingANodeAreOne() throws {
        let messages = try report(
            """
            node a: IntermediateEffect "A"; node b: UndesirableEffect "B"; node c: IntermediateEffect "C";
            node x: Changeable "X"; node both: AndJunctor; node d: IntermediateEffect "D";
            edge a -> b; edge b -> a; edge b -> c; edge c -> b;
            edge a -> both; edge x -> both; edge both -> d; edge d -> a;
            """)
        #expect(messages.contains(loopCandidate("\"A\", \"B\", \"C\"", 1, of: 1)))
        #expect(messages.contains(about("The loop through \"A\", \"D\" stops without \"X\"")))
    }

    @Test("Dependent loops that share a node are told apart, each with what stops it")
    func dependentLoopsAreToldApart() throws {
        let messages = try report(
            """
            node start: Changeable "Start"; node x: Changeable "X"; node y: Changeable "Y";
            node hub: UndesirableEffect "Hub"; node p: IntermediateEffect "P"; node q: IntermediateEffect "Q";
            node withX: AndJunctor; node withY: AndJunctor;
            edge start -> hub; edge hub -> withX; edge x -> withX; edge withX -> p; edge p -> hub;
            edge hub -> withY; edge y -> withY; edge withY -> q; edge q -> hub;
            """)
        #expect(messages.contains(about("The loop through \"Hub\", \"P\" stops without \"X\"")))
        #expect(messages.contains(about("The loop through \"Hub\", \"Q\" stops without \"Y\"")))
    }

    @Test("Two ANDs between the same nodes are two ways round one loop")
    func aSecondAndIsAnotherWayRound() throws {
        let messages = try report(
            """
            node x: Changeable "X"; node y: Changeable "Y"; node withX: AndJunctor; node withY: AndJunctor;
            node a: IntermediateEffect "A"; node b: UndesirableEffect "B";
            edge b -> withX; edge x -> withX; edge withX -> a; edge b -> withY; edge y -> withY; edge withY -> a; edge a -> b;
            """)
        #expect(
            messages.filter { $0.message.contains("loop") } == [
                about("The loop through \"A\", \"B\" stops only when several root causes go")
            ])
    }

    @Test("A loop with a way round that needs no root cause is not listed as dependent too")
    func aWayRoundWithoutTheAndIsEnough() throws {
        let messages = try report(
            """
            node x: Changeable "X"; node both: AndJunctor;
            node a: IntermediateEffect "A"; node b: UndesirableEffect "B";
            edge a -> b; edge b -> a; edge b -> both; edge x -> both; edge both -> a;
            """)
        #expect(!messages.contains { $0.message.hasPrefix("The loop") })
    }

    @Test(
        "A loop of nothing but junctors says nothing, so it is not reported",
        arguments: [
            "edge x -> u; edge x -> p; edge p -> q; edge q -> p;",
            "edge x -> u; edge p -> q; edge q -> p; edge q -> u;",
        ])
    func aLoopOfJunctorsIsNotReported(edges: String) throws {
        let messages = try report(
            "node x: Changeable \"X\"; node u: UndesirableEffect \"U\"; node p: AndJunctor; node q: AndJunctor; " + edges)
        #expect(messages.filter { $0.message.contains("loop") }.isEmpty)
        #expect(messages.contains(candidate("x", "X", 1, of: 1)))
    }

    @Test("A loop of junctors inside a larger loop leaves only the larger one to report")
    func aLoopOfJunctorsInsideALargerOne() throws {
        let messages = try report(
            """
            node x: Changeable "X"; node p: AndJunctor; node q: AndJunctor;
            node a: IntermediateEffect "A"; node b: UndesirableEffect "B";
            edge x -> p; edge p -> q; edge q -> p; edge b -> p; edge q -> a; edge a -> b;
            """)
        #expect(
            messages.filter { $0.message.contains("loop") } == [about("The loop through \"A\", \"B\" stops without \"X\"")])
    }

    @Test("A loop gets no credit for what lies beyond another that would go on without it")
    func aLoopIntoALoopFeedsIt() throws {
        let messages = try report(
            """
            node a: IntermediateEffect "A"; node b: UndesirableEffect "B";
            node c: UndesirableEffect "C"; node d: UndesirableEffect "D";
            edge a -> b; edge b -> a; edge b -> c; edge c -> d; edge d -> c;
            """)
        #expect(messages == [noCoreProblem(among: 3), loopCandidate("\"C\", \"D\"", 2, of: 3)])
    }

    @Test("Where a loop is drawn as closing decides nothing")
    func theBackLinkIsNotRead() throws {
        let plain = "node a: IntermediateEffect \"A\"; node b: UndesirableEffect \"B\"; edge a -> b; edge b -> a"
        #expect(try report(plain + ";") == report(plain + " [backLink: true];"))
    }
}
