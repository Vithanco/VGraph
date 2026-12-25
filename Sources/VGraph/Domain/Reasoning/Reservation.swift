/// Where a [[Hunch]] stands. Only a person moves it on (ADR-0044).
public enum HunchState: Hashable, Sendable {
    case open
    case accepted
    case answered
    case dismissed

    public var value: String {
        switch self {
        case .open: return "open"
        case .accepted: return "accepted"
        case .answered: return "answered"
        case .dismissed: return "dismissed"
        }
    }

    init?(_ value: String) {
        guard let state = [HunchState.open, .accepted, .answered, .dismissed].first(where: { $0.value == value }) else { return nil }
        self = state
    }
}

public struct Hunch: Hashable, Sendable {
    public let state: HunchState
    /// Nil for a doubt nobody can explain yet.
    public let text: String?
    public let answer: String?

    public init(_ state: HunchState, _ text: String? = nil, because answer: String? = nil) {
        self.state = state
        self.text = text
        self.answer = answer
    }

    fileprivate init?(_ words: [VGLList.Word]) {
        guard case .name(let name)? = words.first, let state = HunchState(name) else { return nil }
        var rest = Array(words.dropFirst())
        var text: String?
        if case .text(let first)? = rest.first {
            text = first
            rest.removeFirst()
        }
        switch rest.count {
        case 0: self.init(state, text)
        case 2:
            guard rest[0] == .name("because"), case .text(let answer) = rest[1] else { return nil }
            self.init(state, text, because: answer)
        default: return nil
        }
    }

    fileprivate var words: [VGLList.Word] {
        [.name(state.value)] + (text.map { [.text($0)] } ?? []) + (answer.map { [.name("because"), .text($0)] } ?? [])
    }
}

/// A [[Reservation]]: one category's doubt about one box or [[Logical edge]].
public struct Reservation: AttributeType {
    public let hunches: [Hunch]

    public init(_ hunches: [Hunch]) { self.hunches = hunches }

    public static let typeName: String = "Reservation"

    public var asString: String { VGLList(hunches.map { $0.words }).asString }

    public static func fromString(_ string: String) throws(VError) -> Reservation {
        guard let list = VGLList(string) else { throw .conversionError(from: string, to: typeName) }
        let hunches = list.entries.compactMap { Hunch($0) }
        guard hunches.count == list.entries.count else { throw .conversionError(from: string, to: typeName) }
        return Reservation(hunches)
    }
}

/// A category as one kind of element carries it: Clarity doubts a box or a logical
/// edge, every other category only one of them.
public struct ReservationCategory: Sendable {
    public let name: String
    public let attribute: TypedAttributeDefinition<Reservation>

    private init(_ name: String, _ key: String, _ target: AttributeTarget, _ question: String) {
        self.name = name
        attribute = TypedAttributeDefinition(
            id: .init(rawValue: "\(target == .node ? "node" : "edge").\(key)"), name: name, description: question,
            defaultValue: Reservation([]), target: target)
    }

    public static let ofBoxes: [ReservationCategory] = [
        .init("Clarity", "clarity", .node, "Would somebody else understand it the same way?"),
        .init("Entity Existence", "entityExistence", .node, "Is it a fact?"),
        .init("Additional Cause", "additionalCause", .node, "Could it also have another cause?"),
    ]

    public static let ofLogicalEdges: [ReservationCategory] = [
        .init("Clarity", "clarity", .edge, "Would somebody else understand it the same way?"),
        .init("Causality Existence", "causalityExistence", .edge, "Does the cause really lead to the effect?"),
        .init("Cause Sufficiency", "causeSufficiency", .edge, "Is it enough on its own?"),
        .init("Cause-Effect Reversal", "causeEffectReversal", .edge, "Could the effect be the cause?"),
        .init("Predicted Effect Existence", "predictedEffectExistence", .edge, "What else should we see if it were true?"),
        .init("Tautology", "tautology", .edge, "Is the effect the only evidence for the cause?"),
    ]
}

extension Attributes.Node {
    public static let reviewed = TypedAttributeDefinition<ReviewedWording>(
        id: "node.reviewed", name: "Reviewed", description: "The wording of the box and its causes when it was last reviewed",
        defaultValue: .never, target: .node)

    static let ofReview: [AttributeDefinition] = ReservationCategory.ofBoxes.map { $0.attribute.asDefinition } + [reviewed.asDefinition]
}

extension Attributes.Edge {
    public static let reviewed = TypedAttributeDefinition<ReviewedWording>(
        id: "edge.reviewed", name: "Reviewed", description: "The wording of the logical edge when it was last reviewed",
        defaultValue: .never, target: .edge)

    static let ofReview: [AttributeDefinition] =
        ReservationCategory.ofLogicalEdges.map { $0.attribute.asDefinition } + [reviewed.asDefinition]
}

extension Attributes {
    static let ofReview: Set<Attribute.Id> = Set((Node.ofReview + Edge.ofReview).map { $0.id })

    /// The keys that take a list in VGL, as ``AttributeDefinition/vglKey`` spells them.
    public static let listKeys: Set<String> = Set((Node.ofReview + Edge.ofReview).map { $0.vglKey })
}

extension AttributeDefinition {
    public var holdsAList: Bool { Attributes.ofReview.contains(id) }
}
