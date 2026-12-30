extension Notations {

    public struct Ibis: NotationDeclaration {

        public static var namedQualityChecks: [QualityCheckSpec] { [.noParallelEdges] }
        public static let id: Identifier<Notation> = .init(rawValue: "Ibis")
        public static let description =
            "Models arguments and decisions as Questions, Answers, Pros, Cons, and Decisions, enabling structured exploration of any problem."

        // MARK: - Self-description
        // These properties power the `metadescription IBIS` VGL statement and feed the
        // Markdown self-description document. Factual content is lifted from the
        // Vithanco website notation page; editorial/narrative parts remain on the web.

        public static let purpose: String = """
            Issue-Based Information Systems (IBIS) can display any conversation or thought \
            process with just four node types — Questions, Answers/Ideas, Pros, and Cons — \
            and a fifth, Decision, for the answer the group settles on. \
            Adding questions to any other node lets you explore each part of the diagram \
            in any depth needed, which makes IBIS well suited to "wicked" problems where \
            the structure of the problem itself is under debate.
            """

        public static let whenToUse: [String] = [
            "Mapping an open-ended question or wicked problem where several answers are worth comparing.",
            "Capturing a dialogue or group discussion so the branching arguments stay legible.",
            "Structuring a self-coaching or decision session: question → ideas → pros/cons → decision.",
            "Probing the assumptions behind an answer, a pro, or a con by attaching a follow-up question to it.",
        ]

        public static let history: String = """
            Werner Kunz and Horst Rittel invented the Issue-Based Information System (IBIS) \
            notation in 1970 as an argumentation-based approach to support the analysis of \
            so-called "wicked" problems. Jeff Conklin later popularised the technique as \
            Dialogue Mapping, using IBIS to capture group conversations in real time.
            """

        public static let references: [NotationReference] = [
            NotationReference(
                title: "Issues as Elements of Information Systems (Kunz & Rittel, 1970)",
                url: "https://www.researchgate.net/publication/246907404_Issues_as_Elements_of_Information_Systems"
            ),
            NotationReference(
                title: "Issue-based information system (Wikipedia)",
                url: "https://en.wikipedia.org/wiki/Issue-based_information_system"
            ),
            NotationReference(
                title: "Dialogue Mapping — Jeff Conklin",
                url: "https://www.goodreads.com/book/show/19093260-dialogue-mapping"
            ),
        ]

        // Color palette — from Vithanco Diagram Style Guide.
        // Dark variants derived via `ColorMath.darkOf`.
        public static let questionFill = SemanticColor(id: "ibis.question.fill", lightHex: "#f0ebff")
        public static let questionBorder = SemanticColor(id: "ibis.question.border", lightHex: "#6038d0")
        public static let questionText = SemanticColor(id: "ibis.question.text", lightHex: "#301878")
        public static let answerFill = SemanticColor(id: "ibis.answer.fill", lightHex: "#fff8e8")
        public static let answerBorder = SemanticColor(id: "ibis.answer.border", lightHex: "#c08820")
        public static let answerText = SemanticColor(id: "ibis.answer.text", lightHex: "#784808")
        public static let proFill = SemanticColor(id: "ibis.pro.fill", lightHex: "#ebfff2")
        public static let proBorder = SemanticColor(id: "ibis.pro.border", lightHex: "#20a048")
        public static let proText = SemanticColor(id: "ibis.pro.text", lightHex: "#085828")
        public static let conFill = SemanticColor(id: "ibis.con.fill", lightHex: "#ffebeb")
        public static let conBorder = SemanticColor(id: "ibis.con.border", lightHex: "#d03048")
        public static let conText = SemanticColor(id: "ibis.con.text", lightHex: "#881028")
        public static let decisionFill = SemanticColor(id: "ibis.decision.fill", lightHex: "#deeeff")
        public static let decisionBorder = SemanticColor(id: "ibis.decision.border", lightHex: "#1878c8")
        public static let decisionText = SemanticColor(id: "ibis.decision.text", lightHex: "#083878")

        public struct NodeTypes: NotationNodeTypes {
            public static var all: [NodeType] {
                return [Self.question, Self.answer, Self.pro, Self.con, Self.decision]
            }

            public static var allDefinitions: [NodeTypeDefinition] {
                return [
                    NodeTypeDefinition(
                        question,
                        description: "Questions are the key driver of IBIS. They are the starting point and can be connected to all other node types."
                    ),
                    NodeTypeDefinition(
                        answer,
                        description: "An idea or answer for a question. Answers are evaluated through pro and con arguments.",
                        alsoCalled: ["Idea"]),
                    NodeTypeDefinition(
                        pro,
                        description: "An argument in favour of an answer. Pros help evaluate and decide between competing answers."),
                    NodeTypeDefinition(
                        con,
                        description: "An argument against an answer. Cons help evaluate and decide between competing answers."),
                    NodeTypeDefinition(
                        decision,
                        description:
                            "The answer the group settled on. An Answer that is chosen becomes the Decision, and keeps its pros and cons."),
                ]
            }

            private static let questionId = "Question"
            private static let answerId = "Answer"
            private static let proId = "Pro"
            private static let conId = "Con"
            private static let decisionId = "Decision"

            public static let question: NodeType = NodeType(rawValue: questionId)
            public static let answer: NodeType = NodeType(rawValue: answerId)
            public static let pro: NodeType = NodeType(rawValue: proId)
            public static let con: NodeType = NodeType(rawValue: conId)
            public static let decision: NodeType = NodeType(rawValue: decisionId)
        }

        public struct EdgeTypes: NotationEdgeTypes {
            public static var all: [EdgeType] {
                return [
                    Self.questionToQuestion,
                    Self.answerToQuestion,
                    Self.proToQuestion,
                    Self.conToQuestion,
                    Self.questionToAnswer,
                    Self.answerToPro,
                    Self.answerToCon,
                    Self.questionToDecision,
                    Self.decisionToPro,
                    Self.decisionToCon,
                    Self.decisionToQuestion,
                ]
            }

            public static var allDefinitions: [EdgeTypeDefinition] {
                return [
                    EdgeTypeDefinition(
                        questionToQuestion,
                        description: "A question can raise a further question, enabling infinite depth of inquiry."),
                    EdgeTypeDefinition(
                        answerToQuestion,
                        description: "An answer can raise a further question — e.g., to probe its assumptions."),
                    EdgeTypeDefinition(
                        proToQuestion,
                        description: "A pro argument can raise a further question — e.g., to test its validity."),
                    EdgeTypeDefinition(
                        conToQuestion,
                        description: "A con argument can raise a further question — e.g., to explore how to overcome it."),
                    EdgeTypeDefinition(
                        questionToAnswer,
                        description: "A question is answered by this idea or answer."),
                    EdgeTypeDefinition(
                        answerToPro,
                        description: "This answer is supported by a pro argument."),
                    EdgeTypeDefinition(
                        answerToCon,
                        description: "This answer is objected to by a con argument."),
                    EdgeTypeDefinition(
                        questionToDecision,
                        description: "A question is settled by this decision."),
                    EdgeTypeDefinition(
                        decisionToPro,
                        description: "This decision is supported by a pro argument."),
                    EdgeTypeDefinition(
                        decisionToCon,
                        description: "This decision was made in spite of a con argument."),
                    EdgeTypeDefinition(
                        decisionToQuestion,
                        description: "A decision can raise a further question — e.g., who carries it out."),
                ]
            }

            public static let questionToQuestion: EdgeType = EdgeType(
                id: "question_questions_question", from: Notations.Ibis.NodeTypes.question,
                to: Notations.Ibis.NodeTypes.question)
            public static let answerToQuestion: EdgeType = EdgeType(
                id: "answer_questions_question", from: Notations.Ibis.NodeTypes.answer,
                to: Notations.Ibis.NodeTypes.question)
            public static let proToQuestion: EdgeType = EdgeType(
                id: "pro_questions_question", from: Notations.Ibis.NodeTypes.pro,
                to: Notations.Ibis.NodeTypes.question)
            public static let conToQuestion: EdgeType = EdgeType(
                id: "con_questions_question", from: Notations.Ibis.NodeTypes.con,
                to: Notations.Ibis.NodeTypes.question)

            public static let questionToAnswer: EdgeType = EdgeType(
                id: "answered_by", from: Notations.Ibis.NodeTypes.question,
                to: Notations.Ibis.NodeTypes.answer)

            public static let answerToPro: EdgeType = EdgeType(
                id: "supports", from: Notations.Ibis.NodeTypes.answer,
                to: Notations.Ibis.NodeTypes.pro)
            public static let answerToCon: EdgeType = EdgeType(
                id: "objects_to", from: Notations.Ibis.NodeTypes.answer,
                to: Notations.Ibis.NodeTypes.con)

            public static let questionToDecision: EdgeType = EdgeType(
                id: "decided_by", from: Notations.Ibis.NodeTypes.question,
                to: Notations.Ibis.NodeTypes.decision)
            public static let decisionToPro: EdgeType = EdgeType(
                id: "supports_decision", from: Notations.Ibis.NodeTypes.decision,
                to: Notations.Ibis.NodeTypes.pro)
            public static let decisionToCon: EdgeType = EdgeType(
                id: "objects_to_decision", from: Notations.Ibis.NodeTypes.decision,
                to: Notations.Ibis.NodeTypes.con)
            public static let decisionToQuestion: EdgeType = EdgeType(
                id: "decision_questions_question", from: Notations.Ibis.NodeTypes.decision,
                to: Notations.Ibis.NodeTypes.question)
        }

        public static var values: [TypeValues] {
            [
                .badge(NodeTypes.question, "Question", icon: "question", fill: questionFill, border: questionBorder, text: questionText),
                .badge(NodeTypes.answer, "Answer", icon: "answer", fill: answerFill, border: answerBorder, text: answerText),
                .badge(NodeTypes.pro, "Pro", icon: "pro", fill: proFill, border: proBorder, text: proText),
                .badge(NodeTypes.con, "Con", icon: "con", fill: conFill, border: conBorder, text: conText),
                .badge(
                    NodeTypes.decision, "Decision", icon: "decision", fill: decisionFill, border: decisionBorder, text: decisionText,
                    filled: true),
            ]
        }

        // MARK: - Quality Checks

        public static var qualityChecks: [QualityCheck] {
            [
                QualityCheckRegistry.treeStructure,
                QualityCheck(
                    "unansweredQuestions", rule: "Every Question has at least one Answer or a Decision.", findings: unansweredQuestions),
            ]
        }

        static func unansweredQuestions(_ graph: VGraph) -> [MessageWithSeverity] {
            let topology = GraphTopology(edges: graph.edges)
            return graph.nodes(ofType: NodeTypes.question).filter { !hasAnswer($0) }.map { question in
                MessageWithSeverity(
                    message:
                        "Question \"\(graph.name(of: question))\" has no Answer — every Question should have at least one Answer or a Decision",
                    severity: .warning,
                    target: .node(question.description)
                )
            }

            func hasAnswer(_ question: Node) -> Bool {
                topology.outgoingEdges(of: question).contains { edge in
                    let type = try? graph.nodeType(for: edge.to)
                    return type == NodeTypes.answer || type == NodeTypes.decision
                }
            }
        }
    }

}

extension Notations.Ibis {
    public static var counterexamples: [Counterexample] {
        [
            Counterexample(
                "noParallelEdges",
                """
                vgraph offsite: IBIS "Team offsite" {
                    node where: Question "Where should we hold the offsite?";
                    node mountains: Answer "A lodge in the mountains";
                    edge where -> mountains;
                    edge where -> mountains;
                }
                """),
            Counterexample(
                "treeStructure",
                """
                vgraph laptops: IBIS "Laptops" {
                    node hires: Question "Which laptop do new hires get?";
                    node contractors: Question "Which laptop do contractors get?";
                    node small: Answer "The 14-inch model";
                    edge hires -> small;
                    edge contractors -> small;
                }
                """),
            Counterexample(
                "unansweredQuestions",
                """
                vgraph release: IBIS "Release risk" {
                    node risk: Question "How do we make Friday releases safer?";
                    node staging: Answer "Add a staging week";
                    node who: Question "Who runs the staging tests?";
                    edge risk -> staging;
                    edge staging -> who;
                }
                """),
        ]
    }
}
