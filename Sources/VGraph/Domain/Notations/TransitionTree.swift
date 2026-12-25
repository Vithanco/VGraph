extension Notations {

    /// Transition Tree (TRT) is an implementation planning tool from Theory of Constraints.
    /// It uses cause-and-effect logic to answer "HOW TO CAUSE the change?" by providing
    /// a detailed, step-by-step set of actions needed to implement the desired change
    /// within an organization.
    /// TRT bridges the gap between knowing what to change (from FRT) and actually
    /// implementing those changes through concrete action steps.
    public struct TransitionTree: SufficientCauseTree {

        public static var step: TransformStep? { VGraph.recordBackLinksStep(leadingTo: [NodeTypes.desirableEffect]) }
        public static let id: Identifier<Notation> = .init(rawValue: "TRT")
        public static let description =
            "Provides a step-by-step action plan for implementing change by linking concrete actions to their expected effects, answering 'How to cause the change?'"

        // MARK: - Self-description

        public static let purpose: String = """
            The Transition Tree is the most granular of the TOC Thinking Process tools. It \
            specifies each action required to implement a change, the existing reality that \
            action acts on, and the effect it produces — using sufficient-cause logic. Unlike \
            a task list, every step in a TRT is a logical claim you can verify and challenge. \
            The TRT bridges the gap between the strategic milestone plan (PRT) and actual \
            execution, answering: "How to cause the change, step by step?"
            """

        public static let whenToUse: [String] = [
            "Implementation planning: converting a Prerequisite Tree milestone plan into concrete, ordered actions.",
            "Communicating a change plan to the team executing it — making the 'why this action' visible, not just 'what to do'.",
            "Reviewing an action plan for logical soundness before execution begins.",
            "Post-implementation review: checking whether actions produced the expected effects and updating the tree.",
            "As the final step in a full TOC Thinking Process sequence (CRT → EC → FRT → PRT → TRT).",
        ]

        public static let history: String = """
            The Transition Tree is the fifth and most tactical of the TOC Thinking Process tools \
            developed by Eliyahu Goldratt. It represents the implementation layer of the full TOC \
            analysis sequence and is described in H. William Dettmer's "The Logical Thinking \
            Process" (2007). In practice, the TRT is used less frequently than the other tools \
            because its level of detail is only warranted for complex, high-stakes change initiatives.
            """

        public static let references: [NotationReference] = [
            NotationReference(
                title: "The Logical Thinking Process — H. William Dettmer",
                url: "https://www.goodreads.com/book/show/839658.The_Logical_Thinking_Process"
            )
        ]

        public struct NodeTypes: SufficientCauseNodeTypes {
            public static var allDefinitions: [NodeTypeDefinition] {
                return [
                    NodeTypeDefinition(
                        undesirableEffect,
                        description:
                            "A current-state problem the plan sets out to eliminate. Tracks what the actions are meant to remove."
                    ),
                    NodeTypeDefinition(
                        intermediateEffect,
                        description:
                            "An expected result of a concrete action. Each action produces an effect that enables the next step in the implementation chain."
                    ),
                    NodeTypeDefinition(
                        desirableEffect,
                        description:
                            "The target condition the plan aims to reach. Confirms that the sequence of actions achieves the intended outcome."),
                    NodeTypeDefinition(
                        given,
                        description:
                            "A condition already present in the environment that enables or constrains the planned actions — not itself an action. Enters the tree without predecessors, like gravity.",
                        alsoCalled: ["Precondition"]),
                    NodeTypeDefinition(
                        changeable,
                        description:
                            "A concrete action taken by the implementer. The primary building block of the Transition Tree — actions drive all subsequent effects.",
                        alsoCalled: ["Action"]),
                    NodeTypeDefinition(
                        andJunctor,
                        description: "Conjunctive cause — all inputs must be present together to produce the downstream effect."),
                ]
            }
        }

        public struct EdgeTypes: SufficientCauseEdgeTypes {
            public static var allDefinitions: [EdgeTypeDefinition] {
                return [
                    EdgeTypeDefinition(
                        undesirableCausesUndesirable,
                        description: "Sufficient cause — one current problem drives another."),
                    EdgeTypeDefinition(
                        undesirableCausesIntermediate,
                        description: "Sufficient cause — a current problem leads to an Intermediate Effect."),
                    EdgeTypeDefinition(
                        undesirableCausesDesirable,
                        description: "Sufficient cause — a current problem leads to a Desirable Effect."),
                    EdgeTypeDefinition(
                        intermediateCausesUndesirable,
                        description: "Sufficient cause — an action's result causes or keeps a current problem."),
                    EdgeTypeDefinition(
                        intermediateCausesIntermediate,
                        description: "Sufficient cause — one action result enables the next step in the implementation chain."),
                    EdgeTypeDefinition(
                        intermediateCausesDesirable,
                        description: "Sufficient cause — an action result leads to the target Desirable Effect."),
                    EdgeTypeDefinition(
                        desirableCausesUndesirable,
                        description:
                            "Sufficient cause — reaching a target state causes a further problem."),
                    EdgeTypeDefinition(
                        desirableCausesIntermediate,
                        description: "Sufficient cause — one Desirable Effect enables a further intermediate step."),
                    EdgeTypeDefinition(
                        desirableCausesDesirable,
                        description: "Sufficient cause — one Desirable Effect reinforces or leads to another. A virtuous-cycle step."),
                    EdgeTypeDefinition(
                        givenCausesUndesirable,
                        description: "Sufficient cause — a pre-existing environmental condition gives rise to a current problem."),
                    EdgeTypeDefinition(
                        givenCausesIntermediate,
                        description: "Sufficient cause — a pre-existing condition contributes to an Intermediate Effect."),
                    EdgeTypeDefinition(
                        givenCausesDesirable,
                        description: "Sufficient cause — a pre-existing condition contributes to a Desirable Effect."),
                    EdgeTypeDefinition(
                        changeableCausesUndesirable,
                        description: "Sufficient cause — a concrete action causes a problem. A negative branch to address."),
                    EdgeTypeDefinition(
                        changeableCausesIntermediate,
                        description: "Sufficient cause — a concrete action produces an Intermediate Effect. The primary implementation link."),
                    EdgeTypeDefinition(
                        changeableCausesDesirable,
                        description: "Sufficient cause — a concrete action directly produces the target Desirable Effect."),
                    EdgeTypeDefinition(
                        undesirableToAndJunctor,
                        description:
                            "A current problem contributes to an AND junctor — all inputs required together to produce the downstream effect."),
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
                        description: "A concrete action contributes to an AND junctor — combined with other inputs to produce the downstream effect."),
                    EdgeTypeDefinition(
                        andJunctorCausesUndesirable,
                        description: "An AND junctor — when all inputs are present — produces a current problem."),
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

extension Notations.TransitionTree {
    public static var counterexamples: [Counterexample] {
        [
            Counterexample(
                "junctorsJoinSeveral",
                """
                vgraph standups: TRT "Daily standups" {
                    node act: Changeable "Introduce daily standups";
                    node both: AndJunctor;
                    node better: DesirableEffect "Better team collaboration";
                    edge act -> both: changeable_to_and_junctor;
                    edge both -> better: and_junctor_causes_desirable;
                }
                """),
            Counterexample(
                "nodesHaveText",
                """
                vgraph standups: TRT "Daily standups" {
                    node act: Changeable "";
                    node better: DesirableEffect "Better team collaboration";
                    edge act -> better: changeable_causes_desirable;
                }
                """),
            Counterexample(
                "noRepeatedText",
                """
                vgraph standups: TRT "Daily standups" {
                    node act: Changeable "Introduce daily standups";
                    node step: IntermediateEffect "Better team collaboration";
                    node better: DesirableEffect "Better team collaboration";
                    edge act -> step: changeable_causes_intermediate;
                    edge step -> better: intermediate_causes_desirable;
                }
                """),
            Counterexample(
                "noParallelEdges",
                """
                vgraph standups: TRT "Daily standups" {
                    node standup: Changeable "Introduce daily standups";
                    node talk: IntermediateEffect "Teams talk every day";
                    node together: DesirableEffect "Better team collaboration";
                    edge standup -> talk: changeable_causes_intermediate;
                    edge talk -> together: intermediate_causes_desirable;
                    edge talk -> together: intermediate_causes_desirable;
                }
                """),
        ]
    }
}
