/// What a Current Reality, Future Reality and Transition Tree have in common: they
/// draw the same causes and effects. What each of those means differs, so every tree
/// writes its own descriptions.
public protocol SufficientCauseTree: NotationDeclaration where NodeTypes: SufficientCauseNodeTypes, EdgeTypes: SufficientCauseEdgeTypes {}

extension SufficientCauseTree {
    public static var namedQualityChecks: [QualityCheckSpec] { [.noParallelEdges, .junctorsJoinSeveral, .nodesHaveText, .noRepeatedText] }
    public static var diagramLogic: DiagramLogic { .sufficientCause }
    public static var sentenceForm: SentenceForm? { .ifThen }

    public static var udeFill: SemanticColor { color("ude.fill", "#fdeef1") }
    public static var udeBorder: SemanticColor { color("ude.border", "#c84060") }
    public static var udeText: SemanticColor { color("ude.text", "#8a1830") }
    public static var imeFill: SemanticColor { color("intermediate.fill", "#edfdf6") }
    public static var imeBorder: SemanticColor { color("intermediate.border", "#20a068") }
    public static var imeText: SemanticColor { color("intermediate.text", "#0a5838") }
    // The design guide has this one only for FRT and TRT; the CRT borrows it.
    public static var deFill: SemanticColor { color("desiredEffect.fill", "#d8fce0") }
    public static var deBorder: SemanticColor { color("desiredEffect.border", "#18a848") }
    public static var deText: SemanticColor { color("desiredEffect.text", "#085028") }
    public static var givFill: SemanticColor { color("given.fill", "#edf0fd") }
    public static var givBorder: SemanticColor { color("given.border", "#4858c8") }
    public static var givText: SemanticColor { color("given.text", "#202878") }
    public static var chgFill: SemanticColor { color("change.fill", "#fdf6ed") }
    public static var chgBorder: SemanticColor { color("change.border", "#c07820") }
    public static var chgText: SemanticColor { color("change.text", "#784808") }

    private static func color(_ role: String, _ lightHex: String) -> SemanticColor {
        SemanticColor(id: "\(id.description.lowercased()).\(role)", lightHex: lightHex)
    }

    public static var values: [TypeValues] {
        [
            .badge(NodeTypes.undesirableEffect, "UDE", icon: "undesirable-effect", fill: udeFill, border: udeBorder, text: udeText),
            .badge(NodeTypes.intermediateEffect, "IME", icon: "intermediate-effect", fill: imeFill, border: imeBorder, text: imeText),
            .badge(NodeTypes.desirableEffect, "DE", icon: "desirable-effect", fill: deFill, border: deBorder, text: deText),
            .badge(NodeTypes.given, "Given", icon: "given", fill: givFill, border: givBorder, text: givText),
            .badge(NodeTypes.changeable, "CHG", icon: "changeable", fill: chgFill, border: chgBorder, text: chgText),
            .junctor(NodeTypes.andJunctor),
            // Causes at the bottom, effects flow upward.
            .diagram([Attributes.Group.layoutDirection(.bottomToTop)]),
        ]
    }
}

public protocol SufficientCauseNodeTypes: NotationNodeTypes {}

extension SufficientCauseNodeTypes {
    public static var all: [NodeType] {
        [undesirableEffect, intermediateEffect, desirableEffect, given, changeable, andJunctor]
    }

    public static var undesirableEffect: NodeType { NodeType(rawValue: "UndesirableEffect") }
    public static var intermediateEffect: NodeType { NodeType(rawValue: "IntermediateEffect") }
    public static var desirableEffect: NodeType { NodeType(rawValue: "DesirableEffect") }
    public static var given: NodeType { NodeType(rawValue: "Given") }
    public static var changeable: NodeType { NodeType(rawValue: "Changeable") }
    public static var andJunctor: NodeType { .andJunctor }
}

private enum Causes: SufficientCauseNodeTypes {}

public protocol SufficientCauseEdgeTypes: NotationEdgeTypes {}

extension SufficientCauseEdgeTypes {
    public static var all: [EdgeType] {
        [
            undesirableCausesUndesirable,
            undesirableCausesIntermediate,
            undesirableCausesDesirable,
            intermediateCausesUndesirable,
            intermediateCausesIntermediate,
            intermediateCausesDesirable,
            desirableCausesUndesirable,
            desirableCausesIntermediate,
            desirableCausesDesirable,
            givenCausesUndesirable,
            givenCausesIntermediate,
            givenCausesDesirable,
            changeableCausesUndesirable,
            changeableCausesIntermediate,
            changeableCausesDesirable,
            undesirableToAndJunctor,
            intermediateToAndJunctor,
            desirableToAndJunctor,
            givenToAndJunctor,
            changeableToAndJunctor,
            andJunctorCausesUndesirable,
            andJunctorCausesIntermediate,
            andJunctorCausesDesirable,
        ]
    }

    public static var undesirableCausesUndesirable: EdgeType {
        EdgeType(id: "undesirable_causes_undesirable", from: Causes.undesirableEffect, to: Causes.undesirableEffect)
    }
    public static var undesirableCausesIntermediate: EdgeType {
        EdgeType(id: "undesirable_causes_intermediate", from: Causes.undesirableEffect, to: Causes.intermediateEffect)
    }
    public static var undesirableCausesDesirable: EdgeType {
        EdgeType(id: "undesirable_causes_desirable", from: Causes.undesirableEffect, to: Causes.desirableEffect)
    }
    public static var intermediateCausesUndesirable: EdgeType {
        EdgeType(id: "intermediate_causes_undesirable", from: Causes.intermediateEffect, to: Causes.undesirableEffect)
    }
    public static var intermediateCausesIntermediate: EdgeType {
        EdgeType(id: "intermediate_causes_intermediate", from: Causes.intermediateEffect, to: Causes.intermediateEffect)
    }
    public static var intermediateCausesDesirable: EdgeType {
        EdgeType(id: "intermediate_causes_desirable", from: Causes.intermediateEffect, to: Causes.desirableEffect)
    }
    public static var desirableCausesUndesirable: EdgeType {
        EdgeType(id: "desirable_causes_undesirable", from: Causes.desirableEffect, to: Causes.undesirableEffect)
    }
    public static var desirableCausesIntermediate: EdgeType {
        EdgeType(id: "desirable_causes_intermediate", from: Causes.desirableEffect, to: Causes.intermediateEffect)
    }
    public static var desirableCausesDesirable: EdgeType {
        EdgeType(id: "desirable_causes_desirable", from: Causes.desirableEffect, to: Causes.desirableEffect)
    }
    public static var givenCausesUndesirable: EdgeType {
        EdgeType(id: "given_causes_undesirable", from: Causes.given, to: Causes.undesirableEffect)
    }
    public static var givenCausesIntermediate: EdgeType {
        EdgeType(id: "given_causes_intermediate", from: Causes.given, to: Causes.intermediateEffect)
    }
    public static var givenCausesDesirable: EdgeType {
        EdgeType(id: "given_causes_desirable", from: Causes.given, to: Causes.desirableEffect)
    }
    public static var changeableCausesUndesirable: EdgeType {
        EdgeType(id: "changeable_causes_undesirable", from: Causes.changeable, to: Causes.undesirableEffect)
    }
    public static var changeableCausesIntermediate: EdgeType {
        EdgeType(id: "changeable_causes_intermediate", from: Causes.changeable, to: Causes.intermediateEffect)
    }
    public static var changeableCausesDesirable: EdgeType {
        EdgeType(id: "changeable_causes_desirable", from: Causes.changeable, to: Causes.desirableEffect)
    }
    public static var undesirableToAndJunctor: EdgeType {
        EdgeType(id: "undesirable_to_and_junctor", from: Causes.undesirableEffect, to: Causes.andJunctor)
    }
    public static var intermediateToAndJunctor: EdgeType {
        EdgeType(id: "intermediate_to_and_junctor", from: Causes.intermediateEffect, to: Causes.andJunctor)
    }
    public static var desirableToAndJunctor: EdgeType {
        EdgeType(id: "desirable_to_and_junctor", from: Causes.desirableEffect, to: Causes.andJunctor)
    }
    public static var givenToAndJunctor: EdgeType {
        EdgeType(id: "given_to_and_junctor", from: Causes.given, to: Causes.andJunctor)
    }
    public static var changeableToAndJunctor: EdgeType {
        EdgeType(id: "changeable_to_and_junctor", from: Causes.changeable, to: Causes.andJunctor)
    }
    public static var andJunctorCausesUndesirable: EdgeType {
        EdgeType(id: "and_junctor_causes_undesirable", from: Causes.andJunctor, to: Causes.undesirableEffect)
    }
    public static var andJunctorCausesIntermediate: EdgeType {
        EdgeType(id: "and_junctor_causes_intermediate", from: Causes.andJunctor, to: Causes.intermediateEffect)
    }
    public static var andJunctorCausesDesirable: EdgeType {
        EdgeType(id: "and_junctor_causes_desirable", from: Causes.andJunctor, to: Causes.desirableEffect)
    }
}
