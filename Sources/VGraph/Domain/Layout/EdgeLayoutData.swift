public struct ArrowHeadData: VProtocol {
    public let shape: Shape
    public let color: String

    public init(shape: Shape, color: String) {
        self.shape = shape
        self.color = color
    }
}

public struct LabelData: VProtocol {
    public let text: String
    public let position: VPoint
    public let fontSize: Double?
    public let fontFamily: String?

    public init(text: String, position: VPoint, fontSize: Double? = nil, fontFamily: String? = nil) {
        self.text = text
        self.position = position
        self.fontSize = fontSize
        self.fontFamily = fontFamily
    }
}

public struct EdgeLayoutData: AttributeType {
    /// B-spline control points defining the edge curve
    /// Format: 3n+1 points where point[0] is start, then groups of 3 for cubic Bezier curves
    public let splinePoints: [VPoint]
    public let arrowHead: ArrowHeadData?
    public let arrowTail: ArrowHeadData?
    public let color: String?
    public let style: String?
    public let penwidth: Double?
    public let label: LabelData?
    public let headLabel: LabelData?
    public let tailLabel: LabelData?

    public init(
        splinePoints: [VPoint],
        arrowHead: ArrowHeadData? = nil,
        arrowTail: ArrowHeadData? = nil,
        color: String? = nil,
        style: String? = nil,
        penwidth: Double? = nil,
        label: LabelData? = nil,
        headLabel: LabelData? = nil,
        tailLabel: LabelData? = nil
    ) {
        self.splinePoints = splinePoints
        self.arrowHead = arrowHead
        self.arrowTail = arrowTail
        self.color = color
        self.style = style
        self.penwidth = penwidth
        self.label = label
        self.headLabel = headLabel
        self.tailLabel = tailLabel
    }

    var turnedRound: EdgeLayoutData {
        EdgeLayoutData(
            splinePoints: splinePoints.reversed(), arrowHead: arrowTail, arrowTail: arrowHead, color: color,
            style: style, penwidth: penwidth, label: label, headLabel: tailLabel, tailLabel: headLabel)
    }

    // MARK: - AttributeType conformance

    public static var typeName: String { "EdgeLayoutData" }

    public var asString: String {
        var fields = ["\"splinePoints\":[" + splinePoints.map { LayoutDataText.point($0) }.joined(separator: ",") + "]"]
        if let arrowHead { fields.append("\"arrowHead\":" + Self.text(of: arrowHead)) }
        if let arrowTail { fields.append("\"arrowTail\":" + Self.text(of: arrowTail)) }
        if let color { fields.append("\"color\":" + StringEscaping.quoted(color)) }
        if let style { fields.append("\"style\":" + StringEscaping.quoted(style)) }
        if let penwidth { fields.append("\"penwidth\":\(penwidth)") }
        if let label { fields.append("\"label\":" + Self.text(of: label)) }
        if let headLabel { fields.append("\"headLabel\":" + Self.text(of: headLabel)) }
        if let tailLabel { fields.append("\"tailLabel\":" + Self.text(of: tailLabel)) }
        return "{" + fields.joined(separator: ",") + "}"
    }

    public static func fromString(_ string: String) throws(VError) -> EdgeLayoutData {
        let text = LayoutDataText.text(string)
        let splinePoints = splinePoints(in: text)
        guard !splinePoints.isEmpty else {
            throw VError.parsingError("EdgeLayoutData: missing or empty splinePoints field")
        }
        return EdgeLayoutData(
            splinePoints: splinePoints,
            arrowHead: arrow("arrowHead", in: text),
            arrowTail: arrow("arrowTail", in: text),
            color: LayoutDataText.string("color", in: outsideArrows(text)),
            style: LayoutDataText.string("style", in: text),
            penwidth: LayoutDataText.double("penwidth", in: text),
            label: label("label", in: text),
            headLabel: label("headLabel", in: text),
            tailLabel: label("tailLabel", in: text)
        )
    }

    private static func text(of arrow: ArrowHeadData) -> String {
        "{\"shape\":\(arrow.shape.asString),\"color\":\(StringEscaping.quoted(arrow.color))}"
    }

    private static func text(of label: LabelData) -> String {
        var fields = ["\"text\":" + StringEscaping.quoted(label.text), "\"position\":" + LayoutDataText.point(label.position)]
        if let fontSize = label.fontSize { fields.append("\"fontSize\":\(fontSize)") }
        if let fontFamily = label.fontFamily { fields.append("\"fontFamily\":" + StringEscaping.quoted(fontFamily)) }
        return "{" + fields.joined(separator: ",") + "}"
    }

    private static func splinePoints(in text: LayoutDataText.Text) -> [VPoint] {
        guard let start = LayoutDataText.end(of: "\"splinePoints\":[", in: text),
            let end = text[start...].firstIndex(of: UInt8(ascii: "]"))
        else { return [] }
        return LayoutDataText.points(in: text[start..<end])
    }

    private static func arrow(_ key: String, in text: LayoutDataText.Text) -> ArrowHeadData? {
        guard let body = LayoutDataText.object(key, in: text),
            let color = LayoutDataText.string("color", in: body),
            let shapeBody = LayoutDataText.object("shape", in: body),
            let shape = try? Shape.reading(shapeBody)
        else { return nil }
        return ArrowHeadData(shape: shape, color: color)
    }

    /// The edge's own fields: an arrow carries a `color` of its own.
    private static func outsideArrows(_ text: LayoutDataText.Text) -> LayoutDataText.Text {
        ["arrowHead", "arrowTail"].reduce(text) { remaining, key in
            guard let body = LayoutDataText.objectRange(key, in: remaining) else { return remaining }
            return (remaining[..<body.lowerBound] + remaining[body.upperBound...])
        }
    }

    private static func label(_ key: String, in text: LayoutDataText.Text) -> LabelData? {
        guard let body = LayoutDataText.object(key, in: text),
            let words = LayoutDataText.string("text", in: body),
            let position = LayoutDataText.object("position", in: body),
            let x = LayoutDataText.double("x", in: position),
            let y = LayoutDataText.double("y", in: position)
        else { return nil }
        return LabelData(
            text: words, position: VPoint(x: x, y: y), fontSize: LayoutDataText.double("fontSize", in: body),
            fontFamily: LayoutDataText.string("fontFamily", in: body))
    }
}
