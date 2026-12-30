public struct VRect: VProtocol {
    public let origin: VPoint
    public let size: VSize

    public init(origin: VPoint, size: VSize) {
        self.origin = origin
        self.size = size
    }
}

extension VRect {
    public var x: Double { return self.origin.x }
    public var y: Double { return self.origin.y }
    public var width: Double { return self.size.width }
    public var height: Double { return self.size.height }
    public var minX: Double { return self.x }
    public var maxX: Double { return self.x + self.width }
    public var minY: Double { return self.y }
    public var maxY: Double { return self.y + self.height }
    public var midX: Double { return self.x + self.width / 2 }
    public var midY: Double { return self.y + self.height / 2 }

    public var center: VPoint { VPoint(x: midX, y: midY) }

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.init(origin: VPoint(x: x, y: y), size: VSize(width: width, height: height))
    }

    public init(center: VPoint, size: VSize) {
        self.init(origin: VPoint(x: center.x - size.width / 2, y: center.y - size.height / 2), size: size)
    }

    public init(minX: Double, minY: Double, maxX: Double, maxY: Double) {
        self.init(origin: VPoint(x: minX, y: minY), size: VSize(width: maxX - minX, height: maxY - minY))
    }

    public init?(holding points: [VPoint]) {
        guard let first = points.first else { return nil }
        var (low, high) = (first, first)
        for point in points {
            low = VPoint(x: min(low.x, point.x), y: min(low.y, point.y))
            high = VPoint(x: max(high.x, point.x), y: max(high.y, point.y))
        }
        self.init(minX: low.x, minY: low.y, maxX: high.x, maxY: high.y)
    }

    public static let zero = VRect(origin: .zero, size: .zero)

    /// Rectangles that only touch share no area, so they do not intersect.
    public func intersects(_ other: VRect) -> Bool {
        overlapArea(with: other) > 0
    }

    public func overlapArea(with other: VRect) -> Double {
        let width = min(maxX, other.maxX) - max(minX, other.minX)
        let height = min(maxY, other.maxY) - max(minY, other.minY)
        return width > 0 && height > 0 ? width * height : 0
    }

    public func grown(by margin: Double) -> VRect {
        VRect(x: x - margin, y: y - margin, width: width + 2 * margin, height: height + 2 * margin)
    }

    /// Cuts the straight line down to what lies between the box's sides, one side after another.
    public func isCrossed(from: VPoint, to: VPoint) -> Bool {
        let run = to - from
        var (start, end) = (0.0, 1.0)
        for (step, low, high) in [(run.x, minX - from.x, maxX - from.x), (run.y, minY - from.y, maxY - from.y)] {
            if step == 0 {
                if low >= 0 || high <= 0 { return false }
            } else {
                start = max(start, min(low / step, high / step))
                end = min(end, max(low / step, high / step))
            }
        }
        return start < end
    }
}

extension VRect: AttributeType {
    public static var typeName: String {
        return "VRect"
    }

    /// `x,y,width,height`.
    public static func fromString(_ string: String) throws(VError) -> VRect {
        guard let numbers = commaSeparatedNumbers(string, count: 4) else {
            throw VError.conversionError(from: string, to: Self.typeName)
        }
        return VRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3])
    }

    public var asString: String {
        return "\(origin.x),\(origin.y),\(size.width),\(size.height)"
    }
}
