extension Notations {

    public struct Bbs: NotationDeclaration {

        public static var namedQualityChecks: [QualityCheckSpec] { [.noParallelEdges] }
        public static let id: Identifier<Notation> = .init(rawValue: "BBS")
        public static var diagramLogic: DiagramLogic { .necessaryCondition }
        public static var reportedNodeTypes: [NodeType] { [NodeTypes.benefit] }
        public static let description =
            "The plan at the heart of a business case: from the investment objectives back through the benefits and business changes they need to the enablers that make them possible."

        // MARK: - Self-description

        public static let purpose: String = """
            The Benefit Breakdown Structure is the plan at the heart of a business case: it shows \
            how an investment turns into the benefits it promises. It works backwards from the \
            Investment Objectives (why invest) to the Benefits that achieve them (the value \
            delivered), the Business Changes that realise each Benefit (what the organisation will \
            do differently), and the Enablers that make those changes possible (what the project \
            delivers). Every Enabler then traces to a Benefit and every Benefit to an Investment \
            Objective, which exposes deliverables that create no value.
            """

        public static let whenToUse: [String] = [
            "Structuring a business case: showing how the investment turns into the benefits it promises.",
            "Prioritising deliverables: those that don't connect to a benefit can be cut or deferred.",
            "Portfolio management: ensuring each initiative traces to an organisational objective.",
            "Post-project benefit reviews: checking whether promised benefits actually materialised.",
            "Stakeholder alignment: showing executives and delivery teams how their work connects to strategy.",
        ]

        public static let history: String = """
            The Benefit Breakdown Structure is based on Gerald Bradley's Benefits Dependency \
            Network, introduced in his book "Benefit Realisation Management" (2006, 2nd ed. 2010). \
            It was adopted and popularised by the UK government's Managing Successful Programmes \
            (MSP) framework. The underlying idea — that projects should be justified by the \
            benefits they enable, not the outputs they produce — connects to the broader benefits \
            management movement in programme and portfolio management.
            """

        public static let references: [NotationReference] = [
            NotationReference(
                title: "Benefit Realisation Management — Gerald Bradley",
                url: "https://www.goodreads.com/book/show/6778892-benefit-realisation-management"
            )
        ]

        // Color palette — from Vithanco Diagram Style Guide
        public static let ioFill = SemanticColor(id: "bbs.io.fill", lightHex: "#e8f0ff")
        public static let ioBorder = SemanticColor(id: "bbs.io.border", lightHex: "#2858d0")
        public static let ioText = SemanticColor(id: "bbs.io.text", lightHex: "#0a2878")
        public static let benFill = SemanticColor(id: "bbs.benefit.fill", lightHex: "#ebfdf2")
        public static let benBorder = SemanticColor(id: "bbs.benefit.border", lightHex: "#209858")
        public static let benText = SemanticColor(id: "bbs.benefit.text", lightHex: "#0a5028")
        public static let bcFill = SemanticColor(id: "bbs.businessCase.fill", lightHex: "#fff4e5")
        public static let bcBorder = SemanticColor(id: "bbs.businessCase.border", lightHex: "#c87820")
        public static let bcText = SemanticColor(id: "bbs.businessCase.text", lightHex: "#6a3c08")
        public static let enFill = SemanticColor(id: "bbs.enabler.fill", lightHex: "#f0ebff")
        public static let enBorder = SemanticColor(id: "bbs.enabler.border", lightHex: "#7038d0")
        public static let enText = SemanticColor(id: "bbs.enabler.text", lightHex: "#3a1878")

        public struct NodeTypes: NotationNodeTypes {
            public static var all: [NodeType] {
                return [Self.investmentObjective, Self.benefit, Self.businessChange, Self.enabler]
            }

            public static var allDefinitions: [NodeTypeDefinition] {
                return [
                    NodeTypeDefinition(
                        investmentObjective,
                        description: "The strategic intent of the initiative, linked to the organisation's strategy — the 'why' of the investment."),
                    NodeTypeDefinition(
                        benefit,
                        description:
                            "An advantage gained by a stakeholder. Benefits are realised through changed business processes, not directly by the project. Ask: which benefits support the Investment Objective?"
                    ),
                    NodeTypeDefinition(
                        businessChange,
                        description:
                            "A changed process that creates the expected benefit each time it is executed. The mechanism through which benefits are delivered. Ask: which processes create the benefit? They need not be formal, nor run more than once."
                    ),
                    NodeTypeDefinition(
                        enabler,
                        description: "A one-off project deliverable that enables the business process to change. The tangible output of the project."),
                ]
            }

            private static let investmentObjectiveId = "InvestmentObjective"
            private static let benefitId = "Benefit"
            private static let businessChangeId = "BusinessChange"
            private static let enablerId = "Enabler"

            public static let investmentObjective: NodeType = NodeType(rawValue: investmentObjectiveId)
            public static let benefit: NodeType = NodeType(rawValue: benefitId)
            public static let businessChange: NodeType = NodeType(rawValue: businessChangeId)
            public static let enabler: NodeType = NodeType(rawValue: enablerId)
        }

        public struct EdgeTypes: NotationEdgeTypes {
            public static var all: [EdgeType] {
                return [
                    Self.investmentObjectiveToBenefit,
                    Self.benefitToBusinessChange,
                    Self.businessChangeToEnabler,
                    Self.investmentObjectiveToInvestmentObjective,
                    Self.benefitToBenefit,
                    Self.businessChangeToBusinessChange,
                    Self.enablerToEnabler,
                ]
            }

            public static var allDefinitions: [EdgeTypeDefinition] {
                return [
                    EdgeTypeDefinition(
                        investmentObjectiveToBenefit,
                        description:
                            "This Benefit is necessary for the Investment Objective. Read: 'In order to achieve the Investment Objective, we must have this Benefit.'"
                    ),
                    EdgeTypeDefinition(
                        benefitToBusinessChange,
                        description:
                            "This Business Change realises the Benefit. Read: 'In order to have the Benefit, we must make this Business Change.'"
                    ),
                    EdgeTypeDefinition(
                        businessChangeToEnabler,
                        description:
                            "This Enabler makes the Business Change possible. Read: 'In order to make the Business Change, we must have this Enabler.'"
                    ),
                    EdgeTypeDefinition(
                        investmentObjectiveToInvestmentObjective,
                        description:
                            "One Investment Objective is necessary for another. Read: 'In order to achieve the second, we must achieve the first.'"
                    ),
                    EdgeTypeDefinition(
                        benefitToBenefit,
                        description:
                            "One Benefit is necessary for another. Read: 'In order to have the second, we must have the first.'"),
                    EdgeTypeDefinition(
                        businessChangeToBusinessChange,
                        description:
                            "One Business Change is necessary for another. Read: 'In order to make the second, we must make the first.'"
                    ),
                    EdgeTypeDefinition(
                        enablerToEnabler,
                        description:
                            "One Enabler is necessary for another. Read: 'In order to have the second, we must have the first.'"),
                ]
            }

            // Cross-type edges (hierarchy) - Enabler -> BusinessChange -> Benefit -> InvestmentObjective
            public static let investmentObjectiveToBenefit: EdgeType = EdgeType(
                id: "requires_benefit",
                from: Notations.Bbs.NodeTypes.benefit,
                to: Notations.Bbs.NodeTypes.investmentObjective)

            public static let benefitToBusinessChange: EdgeType = EdgeType(
                id: "requires_business_change",
                from: Notations.Bbs.NodeTypes.businessChange,
                to: Notations.Bbs.NodeTypes.benefit)

            public static let businessChangeToEnabler: EdgeType = EdgeType(
                id: "requires_enabler",
                from: Notations.Bbs.NodeTypes.enabler,
                to: Notations.Bbs.NodeTypes.businessChange)

            public static let investmentObjectiveToInvestmentObjective: EdgeType = EdgeType(
                id: "objective_requires_objective",
                from: Notations.Bbs.NodeTypes.investmentObjective,
                to: Notations.Bbs.NodeTypes.investmentObjective)

            public static let benefitToBenefit: EdgeType = EdgeType(
                id: "benefit_requires_benefit",
                from: Notations.Bbs.NodeTypes.benefit,
                to: Notations.Bbs.NodeTypes.benefit)

            public static let businessChangeToBusinessChange: EdgeType = EdgeType(
                id: "change_requires_change",
                from: Notations.Bbs.NodeTypes.businessChange,
                to: Notations.Bbs.NodeTypes.businessChange)

            public static let enablerToEnabler: EdgeType = EdgeType(
                id: "enabler_requires_enabler",
                from: Notations.Bbs.NodeTypes.enabler,
                to: Notations.Bbs.NodeTypes.enabler)
        }

        /// Left to right, so the chain reads from the Enablers on the left to the Investment
        /// Objectives on the right.
        public static var values: [TypeValues] {
            [
                .badge(NodeTypes.investmentObjective, "IO", icon: "investment-objective", fill: ioFill, border: ioBorder, text: ioText),
                .badge(NodeTypes.benefit, "Benefit", icon: "benefit", fill: benFill, border: benBorder, text: benText),
                .badge(NodeTypes.businessChange, "Business Change", icon: "business-change", fill: bcFill, border: bcBorder, text: bcText),
                .badge(NodeTypes.enabler, "Enabler", icon: "enabler", fill: enFill, border: enBorder, text: enText),
                .diagram([Attributes.Group.layoutDirection(.leftToRight)]),
            ]
        }

    }

}

extension Notations.Bbs {
    public static var counterexamples: [Counterexample] {
        [
            Counterexample(
                "noParallelEdges",
                """
                vgraph support: BBS "Support" {
                    node goal: InvestmentObjective "Answer every customer within a day";
                    node faster: Benefit "Faster replies";
                    edge faster -> goal: requires_benefit;
                    edge faster -> goal: requires_benefit;
                }
                """)
        ]
    }
}
