// Who decides where the nodes go: ADR-0049.

public enum Layout: EnumAttributeType {
    case auto
    case manual

    public var value: String {
        switch self {
        case .auto: return "auto"
        case .manual: return "manual"
        }
    }

    public var readableName: String {
        switch self {
        case .auto: return "Auto layout"
        case .manual: return "Manual layout"
        }
    }

    public var alias: String { value }

    public static let typeName: String = "Layout"
}

/// The top left corner of a node, in points, counted right and down.
public struct Position: AttributeType {
    public static let none = Position(corner: nil)

    public let corner: VPoint?

    public init(_ corner: VPoint) {
        self.init(corner: corner)
    }

    private init(corner: VPoint?) {
        self.corner = corner
    }

    public static let typeName: String = "Position"

    public var asString: String {
        corner.map { "\($0.x.vglSpelling),\($0.y.vglSpelling)" } ?? ""
    }

    public static func fromString(_ string: String) throws(VError) -> Position {
        guard !string.isEmpty else { return .none }
        guard let numbers = commaSeparatedNumbers(string.filter { $0 != " " }, count: 2), numbers.allSatisfy({ $0.isFinite }) else {
            throw VError.conversionError(from: string, to: typeName)
        }
        return Position(VPoint(x: numbers[0], y: numbers[1]))
    }
}

extension Attributes.Group {
    public static let layout = TypedAttributeDefinition<Layout>(
        id: "graph.layout",
        name: "layout",
        description: "Who decides where the nodes go: auto (the engine) or manual (the author)",
        defaultValue: .auto,
        target: .group
    )
}

extension VGraph {
    /// A view may turn a manual diagram back to auto, but not the other way
    /// round: it has no positions of its own.
    public var isLaidOutByHand: Bool {
        value(Attributes.Group.layout, of: .root, through: .model) == .manual
            && (try? get(attribute: Attributes.Group.layout)) == .manual
    }

    /// `isLaidOutByHand` of the shown view, without working out what it shows.
    public func isLaidOutByHand(inView name: String?) -> Bool {
        guard let name, let layer = try? viewLayer(name) else { return isLaidOutByHand }
        return VGraph(base: self, readLayer: layer).isLaidOutByHand
    }

    public func position(of node: Node) -> VPoint? {
        (try? get(node: node, attribute: Attributes.Node.position))?.corner
    }

    public func positioning(_ corners: [Node: VPoint]) throws(VError) -> VGraph {
        try writing(corners.map { (key: ItemKey($0.key), attribute: Attributes.Node.position(Position($0.value))) })
    }

    /// Where the engine drew the nodes, in whole points: what a file can say in few digits.
    public func drawnCorners() -> [Node: VPoint] {
        nodes.reduce(into: [:]) { corners, node in corners[node] = layoutedBox(of: node)?.origin.inWholePoints }
    }

    public func boxAtPosition(of node: Node) -> VRect? {
        guard let corner = position(of: node), let size = try? get(node: node, attribute: Attributes.Node.layoutedSize) else { return nil }
        return VRect(origin: corner, size: size)
    }

    /// A group has no position of its own: it is where its nodes are.
    func positionOfMembers(of group: Group) throws(VError) -> VPoint? {
        VRect(holding: try allContent(of: group).nodes.compactMap { position(of: $0) })?.origin
    }
}

extension GraphLayoutData {
    /// What an engine made of a [[Manual layout]], put back where the author
    /// has it: an engine counts from the edge of its own drawing, and may know
    /// nothing of groups.
    public func atPositions(of graph: VGraph) -> GraphLayoutData {
        let anchor = graph.nodes.lazy.compactMap { node in graph.boxAtPosition(of: node).map { (node, $0) } }.first
        let placed = anchor.map { moved(toHave: $0.0, at: $0.1.center) } ?? self
        let boxes = graph.nodes.reduce(into: [Node: VRect]()) { boxes, node in
            guard let centre = placed.nodePositions[node.id],
                let size = try? graph.get(node: node, attribute: Attributes.Node.layoutedSize)
            else { return }
            boxes[node] = VRect(center: centre, size: size)
        }
        let frames = graph.groupFrames(around: boxes)
        return GraphLayoutData(
            nodePositions: placed.nodePositions, edgeLayouts: placed.edgeLayouts,
            rootLayout: placed.rootLayout.map { $0.widened(toHold: Array(frames.values)) },
            groupLayouts: Dictionary(uniqueKeysWithValues: frames.map { ($0.key.id.id, GroupLayoutData(boundingBox: $0.value)) }))
    }

    public func moved(toHave node: Node, at centre: VPoint) -> GraphLayoutData {
        nodePositions[node.id].map { moved(by: centre - $0) } ?? self
    }

    public func withLines(_ lines: [String: EdgeLayoutData]) -> GraphLayoutData {
        GraphLayoutData(
            nodePositions: nodePositions, edgeLayouts: edgeLayouts.merging(lines) { $1 },
            rootLayout: rootLayout?.widened(toHold: lines.values.compactMap { VRect(holding: $0.drawnLine()) }),
            groupLayouts: groupLayouts)
    }

    private func moved(by offset: VPoint) -> GraphLayoutData {
        GraphLayoutData(
            nodePositions: nodePositions.mapValues { $0 + offset }, edgeLayouts: edgeLayouts.mapValues { $0.moved(by: offset) },
            rootLayout: rootLayout?.moved(by: offset), groupLayouts: groupLayouts.mapValues { $0.moved(by: offset) })
    }
}

extension GroupLayoutData {
    fileprivate func moved(by offset: VPoint) -> GroupLayoutData {
        GroupLayoutData(
            boundingBox: boundingBox.moved(by: offset), labelPosition: labelPosition.map { $0 + offset }, labelSize: labelSize)
    }

    /// The label keeps its distance from the side it is at.
    fileprivate func widened(toHold frames: [VRect]) -> GroupLayoutData {
        guard let held = VRect(around: frames) else { return self }
        let widened = boundingBox.union(held)
        let label = labelPosition.map { position in
            let atTheTop = position.y < boundingBox.midY
            return VPoint(
                x: position.x + widened.midX - boundingBox.midX,
                y: position.y + (atTheTop ? widened.minY - boundingBox.minY : widened.maxY - boundingBox.maxY))
        }
        return GroupLayoutData(boundingBox: widened, labelPosition: label, labelSize: labelSize)
    }
}

extension EdgeLayoutData {
    fileprivate func moved(by offset: VPoint) -> EdgeLayoutData {
        func moved(_ arrow: ArrowHeadData?) -> ArrowHeadData? {
            arrow.map { ArrowHeadData(shape: $0.shape.moved(by: offset), color: $0.color) }
        }
        func moved(_ label: LabelData?) -> LabelData? {
            label.map {
                LabelData(text: $0.text, position: $0.position + offset, fontSize: $0.fontSize, fontFamily: $0.fontFamily)
            }
        }
        return EdgeLayoutData(
            splinePoints: splinePoints.map { $0 + offset }, arrowHead: moved(arrowHead), arrowTail: moved(arrowTail),
            color: color, style: style, penwidth: penwidth, label: moved(label), headLabel: moved(headLabel),
            tailLabel: moved(tailLabel))
    }
}
