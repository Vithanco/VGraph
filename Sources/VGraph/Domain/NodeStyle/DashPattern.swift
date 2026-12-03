/// A border's dash and gap lengths, alternating from a dash; none is a solid line.
/// Numbers, so that each renderer spells them its own way; VGL spells them `8,4`.
public struct DashPattern: VProtocol, AttributeType, ExpressibleByArrayLiteral {
    public let lengths: [Double]

    public init(_ lengths: [Double]) {
        self.lengths = lengths
    }

    public init(arrayLiteral lengths: Double...) {
        self.init(lengths)
    }

    public static let solid = DashPattern([])

    public var isSolid: Bool { lengths.isEmpty }

    public static let typeName = "DashPattern"

    /// Commas or spaces between lengths: VGL has always read both.
    public static func fromString(_ string: String) throws(VError) -> DashPattern {
        let parts = string.split(whereSeparator: { $0 == "," || $0 == " " })
        var lengths: [Double] = []
        for part in parts {
            guard let length = Double(String(part)), length >= 0, length.isFinite else {
                throw VError.conversionError(from: string, to: typeName)
            }
            lengths.append(length)
        }
        return DashPattern(lengths)
    }

    public var asString: String {
        lengths.map { $0.vglSpelling }.joined(separator: ",")
    }
}
