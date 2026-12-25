extension Notations {

    /// Current Reality Tree (CRT) is a root cause analysis tool from Theory of Constraints.
    /// It uses "If...Then..." logic to answer "WHAT to change?" by modeling cause-and-effect
    /// relationships between undesirable effects and their root causes.
    public struct CurrentRealityTree: SufficientCauseTree {

        public static var step: TransformStep? {
            VGraph.recordBackLinksStep(leadingTo: [NodeTypes.undesirableEffect], describing: whatEachMarkerStandsFor)
        }
        public static let id: Identifier<Notation> = .init(rawValue: "CRT")
        public static let description =
            "Reveals root causes of problems by tracing cause-and-effect links from Undesirable Effects down to core drivers, answering 'What to change?'"

        // MARK: - Self-description

        public static let purpose: String = """
            The Current Reality Tree starts with a set of Undesirable Effects (UDEs) — problems \
            you can observe right now — and traces their cause-and-effect relationships downward \
            until you find the root cause that drives most or all of them. Because everything is \
            connected through "If… then…" sufficient-cause logic, every link in the tree is \
            verifiable. Identifying the root cause answers the first Theory of Constraints \
            question: "What to change?"
            """

        public static let whenToUse: [String] = [
            "Root cause analysis when multiple symptoms suggest a shared underlying cause.",
            "Organisational problem-solving: finding the core policy or constraint that generates most UDEs.",
            "Before designing a solution: confirming what the actual root cause is, not just the most visible symptom.",
            "Team alignment: building shared understanding of why things are the way they are, using logic everyone can challenge.",
            "As the first step in a full TOC Thinking Process analysis before the Evaporating Cloud (EC) and Future Reality Tree (FRT).",
        ]

        public static let history: String = """
            The Current Reality Tree is one of the five Thinking Process tools developed by \
            Eliyahu Goldratt as part of Theory of Constraints in the late 1980s and early 1990s. \
            Goldratt introduced the ideas in his business novel "The Goal" (1984) and formalised \
            the Thinking Processes in "It's Not Luck" (1994). H. William Dettmer later provided \
            a systematic guide in "The Logical Thinking Process" (2007), which remains the \
            standard reference for practitioners.
            """

        public static let references: [NotationReference] = [
            NotationReference(
                title: "The Goal — Eliyahu Goldratt",
                url: "https://www.goodreads.com/book/show/113934.The_Goal"
            ),
            NotationReference(
                title: "The Logical Thinking Process — H. William Dettmer",
                url: "https://www.goodreads.com/book/show/839658.The_Logical_Thinking_Process"
            ),
            NotationReference(
                title: "Theory of Constraints (Wikipedia)",
                url: "https://en.wikipedia.org/wiki/Theory_of_constraints"
            ),
        ]

        public struct NodeTypes: SufficientCauseNodeTypes {
            public static var allDefinitions: [NodeTypeDefinition] {
                return [
                    NodeTypeDefinition(
                        undesirableEffect,
                        description:
                            "A symptom or problem currently observed in the system — the 'undesirable effect' the analysis aims to eliminate."),
                    NodeTypeDefinition(
                        intermediateEffect,
                        description:
                            "A cause-and-effect step between root causes and the top-level undesirable effects. Neither the root cause nor the final symptom."
                    ),
                    NodeTypeDefinition(
                        desirableEffect,
                        description:
                            "A positive condition in the system. Included to show that some causes also produce good outcomes that must be preserved."
                    ),
                    NodeTypeDefinition(
                        given,
                        description:
                            "A condition taken as fixed by the environment — not under the organisation's control and not a candidate for change. Enters the tree without predecessors, like gravity.",
                        alsoCalled: ["Precondition"]),
                    NodeTypeDefinition(
                        changeable,
                        description:
                            "A root cause or condition that the organisation can influence. Candidate injection points for breaking the chain of undesirable effects."
                    ),
                    NodeTypeDefinition(
                        andJunctor,
                        description: "Conjunctive cause — all inputs to this junctor must be present simultaneously to produce the downstream effect."
                    ),
                ]
            }
        }

        public struct EdgeTypes: SufficientCauseEdgeTypes {
            public static var allDefinitions: [EdgeTypeDefinition] {
                return [
                    EdgeTypeDefinition(
                        undesirableCausesUndesirable,
                        description: "Sufficient cause — one Undesirable Effect drives another Undesirable Effect."),
                    EdgeTypeDefinition(
                        undesirableCausesIntermediate,
                        description: "Sufficient cause — an Undesirable Effect drives an Intermediate Effect."),
                    EdgeTypeDefinition(
                        undesirableCausesDesirable,
                        description:
                            "Sufficient cause — an Undesirable Effect also produces a Desirable Effect (to be preserved when eliminating the UDE)."),
                    EdgeTypeDefinition(
                        intermediateCausesUndesirable,
                        description: "Sufficient cause — an Intermediate Effect drives an Undesirable Effect."),
                    EdgeTypeDefinition(
                        intermediateCausesIntermediate,
                        description: "Sufficient cause — one Intermediate Effect drives another Intermediate Effect."),
                    EdgeTypeDefinition(
                        intermediateCausesDesirable,
                        description: "Sufficient cause — an Intermediate Effect also produces a Desirable Effect."),
                    EdgeTypeDefinition(
                        desirableCausesUndesirable,
                        description: "Sufficient cause — a Desirable Effect has an unintended negative consequence."),
                    EdgeTypeDefinition(
                        desirableCausesIntermediate,
                        description: "Sufficient cause — a Desirable Effect drives an Intermediate Effect."),
                    EdgeTypeDefinition(
                        desirableCausesDesirable,
                        description: "Sufficient cause — one Desirable Effect reinforces another Desirable Effect."),
                    EdgeTypeDefinition(
                        givenCausesUndesirable,
                        description: "Sufficient cause — a fixed environmental condition drives an Undesirable Effect."),
                    EdgeTypeDefinition(
                        givenCausesIntermediate,
                        description: "Sufficient cause — a fixed environmental condition drives an Intermediate Effect."),
                    EdgeTypeDefinition(
                        givenCausesDesirable,
                        description: "Sufficient cause — a fixed environmental condition produces a Desirable Effect."),
                    EdgeTypeDefinition(
                        changeableCausesUndesirable,
                        description:
                            "Sufficient cause — a root cause under the organisation's control drives an Undesirable Effect. Primary injection candidate."
                    ),
                    EdgeTypeDefinition(
                        changeableCausesIntermediate,
                        description: "Sufficient cause — a Changeable condition drives an Intermediate Effect."),
                    EdgeTypeDefinition(
                        changeableCausesDesirable,
                        description: "Sufficient cause — a Changeable condition also produces a Desirable Effect to preserve."),
                    EdgeTypeDefinition(
                        undesirableToAndJunctor,
                        description:
                            "An Undesirable Effect contributes to an AND junctor — must combine with all other inputs to produce the downstream effect."
                    ),
                    EdgeTypeDefinition(
                        intermediateToAndJunctor,
                        description: "An Intermediate Effect contributes to an AND junctor."),
                    EdgeTypeDefinition(
                        desirableToAndJunctor,
                        description: "A Desirable Effect contributes to an AND junctor."),
                    EdgeTypeDefinition(
                        givenToAndJunctor,
                        description: "A Given condition contributes to an AND junctor."),
                    EdgeTypeDefinition(
                        changeableToAndJunctor,
                        description: "A Changeable condition contributes to an AND junctor."),
                    EdgeTypeDefinition(
                        andJunctorCausesUndesirable,
                        description: "An AND junctor — when all its inputs are present — drives an Undesirable Effect."),
                    EdgeTypeDefinition(
                        andJunctorCausesIntermediate,
                        description: "An AND junctor drives an Intermediate Effect when all inputs are present."),
                    EdgeTypeDefinition(
                        andJunctorCausesDesirable,
                        description: "An AND junctor drives a Desirable Effect when all inputs are present."),
                ]
            }
        }
    }
}

// MARK: - Core problem

extension Notations.CurrentRealityTree {

    public static var qualityChecks: [QualityCheck] {
        [
            QualityCheck(
                "coreProblem", rule: "A single root cause accounts for at least 70% of the undesirable effects.",
                findings: noCoreProblem)
        ]
    }

    public static var metrics: [GraphAnalysis<[MessageWithSeverity]>] { [rootCauseMetrics] }

    /// Dettmer's threshold: below it, the tree more likely misses a link than has
    /// several independent problems.
    static func noCoreProblem(_ graph: VGraph) -> [MessageWithSeverity] {
        let found = RootCauses(graph)
        guard found.undesirableEffects > 0, found.most * 10 < found.undesirableEffects * 7 else { return [] }
        return [
            MessageWithSeverity(
                message:
                    "No root cause accounts for 70% of the \(found.undesirableEffects) undesirable effects — a link or a deeper cause may be missing",
                severity: .warning)
        ]
    }

    static func rootCauseMetrics(_ graph: VGraph) -> [MessageWithSeverity] {
        let found = RootCauses(graph)
        return coreProblemCandidates(found, in: graph) + whatKeepsLoopsGoing(found, in: graph)
    }

    private static func coreProblemCandidates(_ found: RootCauses, in graph: VGraph) -> [MessageWithSeverity] {
        let most = found.most
        guard most > 0 else { return [] }
        let share = "accounts for \(most) of \(found.undesirableEffects) undesirable effects"
        let loops = found.selfSustaining.filter { $0.effects == most }.map { root in
            MessageWithSeverity(
                message: "Core problem candidate: the self-sustaining loop through \(graph.names(on: root.loop)) \(share)",
                severity: .info)
        }
        let causes = found.causes.filter { $0.effects == most }.map { root in
            MessageWithSeverity(
                message: "Core problem candidate \"\(graph.name(of: root.cause))\" \(share)",
                severity: .info, target: .node(root.cause.description))
        }
        return loops + causes
    }

    private static func whatKeepsLoopsGoing(_ found: RootCauses, in graph: VGraph) -> [MessageWithSeverity] {
        let fed = found.selfSustaining.map { $0.loop }.filter { !$0.causes.isEmpty }.map { loop in
            let causes = listed(loop.causes.map { "\"\(graph.name(of: $0))\"" }, joinedBy: "and")
            return
                "\(causes) \(loop.causes.count == 1 ? "feeds" : "feed") the self-sustaining loop through \(graph.names(on: loop)), which goes on without \(loop.causes.count == 1 ? "it" : "them")"
        }
        let dependent = found.dependentLoops().map { loop in
            let stopping = loop.causes.map { "without \"\(graph.name(of: $0))\"" }
            return "The loop through \(graph.names(on: loop)) stops "
                + (stopping.isEmpty ? "only when several root causes go" : listed(stopping, joinedBy: "or"))
        }
        return (fed + dependent).map { MessageWithSeverity(message: $0, severity: .info) }
    }

    private static func whatEachMarkerStandsFor(_ graph: VGraph) -> [String] {
        let tree = CausalTree(graph)
        let lasting = tree.lasting(without: tree.rootCauses)
        return graph.edgesByLoop.sorted { $0.key < $1.key }.map { loop in
            switch tree.sustenance(ofLoopsAlong: loop.value, within: lasting) {
            case .itself: return "It is self-sustaining: it goes on without any root cause."
            case .rootCauses: return "It is dependent: it stops without a root cause outside it."
            case .mixed: return "It stands for several loops, self-sustaining and dependent ones."
            case nil: return ""
            }
        }
    }
}

extension VGraph {
    fileprivate func names(on loop: RootCauses.Loop) -> String {
        loop.nodes.filter { !isJunctor($0) }.map { "\"\(name(of: $0))\"" }.joined(separator: ", ")
    }
}

extension Notations.CurrentRealityTree {
    public static var counterexamples: [Counterexample] {
        [
            Counterexample(
                "junctorsJoinSeveral",
                """
                vgraph overtime: CRT "Overtime" {
                    node late: Changeable "Orders arrive late in the week";
                    node both: AndJunctor;
                    node overtime: UndesirableEffect "People work overtime";
                    edge late -> both: changeable_to_and_junctor;
                    edge both -> overtime: and_junctor_causes_undesirable;
                }
                """),
            Counterexample(
                "nodesHaveText",
                """
                vgraph overtime: CRT "Overtime" {
                    node late: Changeable "";
                    node overtime: UndesirableEffect "People work overtime";
                    edge late -> overtime: changeable_causes_undesirable;
                }
                """),
            Counterexample(
                "noRepeatedText",
                """
                vgraph overtime: CRT "Overtime" {
                    node late: Changeable "Orders arrive late in the week";
                    node overtime: UndesirableEffect "People work overtime";
                    node again: UndesirableEffect "People work overtime";
                    edge late -> overtime: changeable_causes_undesirable;
                    edge late -> again: changeable_causes_undesirable;
                }
                """),
            Counterexample(
                "coreProblem",
                """
                vgraph rework: CRT "Rework" {
                    node vague: Changeable "Requirements are vague";
                    node rushed: Changeable "Testing is rushed";
                    node rework: UndesirableEffect "Features are reworked";
                    node escapes: UndesirableEffect "Bugs reach customers";
                    edge vague -> rework: changeable_causes_undesirable;
                    edge rushed -> escapes: changeable_causes_undesirable;
                }
                """),
            Counterexample(
                "noParallelEdges",
                """
                vgraph support: CRT "Slow support" {
                    node understaffed: Changeable "Support team is understaffed";
                    node backlog: IntermediateEffect "Tickets pile up";
                    node waiting: UndesirableEffect "Customers wait days for an answer";
                    edge understaffed -> backlog: changeable_causes_intermediate;
                    edge backlog -> waiting: intermediate_causes_undesirable;
                    edge backlog -> waiting: intermediate_causes_undesirable;
                }
                """),
        ]
    }
}
