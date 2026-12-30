/// The width and height an [[Image]] is drawn at, in points.
public struct ImageSize: AttributeType {
    public static let none = ImageSize(size: nil)
    /// For an image that is not there to be measured.
    public static let unknown = VSize(width: 140, height: 100)

    public let size: VSize?

    public init(_ size: VSize) {
        self.init(size: size)
    }

    private init(size: VSize?) {
        self.size = size
    }

    public static let prompt = "Size: width × height, or the width"

    /// As an author types it: a width alone keeps `proportions`, and nothing at all is
    /// the image's own size.
    public init?(typed text: String, proportions: VSize) {
        let written = text.filter { $0 != " " }.map { $0 == "×" || $0 == "x" ? "," : $0 }
        if written.isEmpty {
            self = .none
        } else if let width = Double(String(written)), width.isFinite, width > 0 {
            let height = (width * proportions.height / proportions.width).rounded()
            guard height.isFinite else { return nil }
            self.init(VSize(width: width, height: max(1, height)))
        } else if let size = try? ImageSize.fromString(String(written)) {
            self = size
        } else {
            return nil
        }
    }

    public static let typeName: String = "ImageSize"

    public var asString: String {
        size.map { "\($0.width.vglSpelling),\($0.height.vglSpelling)" } ?? ""
    }

    public static func fromString(_ string: String) throws(VError) -> ImageSize {
        guard !string.isEmpty else { return .none }
        guard let numbers = commaSeparatedNumbers(string.filter { $0 != " " }, count: 2),
            numbers.allSatisfy({ $0.isFinite && $0 > 0 })
        else { throw VError.conversionError(from: string, to: typeName) }
        return ImageSize(VSize(width: numbers[0], height: numbers[1]))
    }
}

extension VSize {
    /// Follows the side that was dragged furthest, in whole points; never too small to grab again.
    public func resized(byDraggingCorner offset: VPoint) -> VSize {
        let byWidth = (width + offset.x) / width
        let byHeight = (height + offset.y) / height
        let wanted = abs(byWidth - 1) > abs(byHeight - 1) ? byWidth : byHeight
        let scale = max(wanted, 16 / min(width, height))
        return VSize(width: (width * scale).rounded(), height: (height * scale).rounded())
    }
}
