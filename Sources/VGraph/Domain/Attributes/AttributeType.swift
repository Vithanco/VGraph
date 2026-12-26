public protocol AttributeType: VProtocol {
    static var typeName: String { get }
    static func fromString(_ string: String) throws(VError) -> Self
    var asString: String { get }
    /// Whether VGL writes a value as a list in brackets (ADR-0044).
    static var isList: Bool { get }
}

extension AttributeType {
    public static var isList: Bool { false }
}
