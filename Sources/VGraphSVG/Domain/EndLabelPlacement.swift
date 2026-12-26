// Graphviz sets an end label at an angle and a distance from the line's end,
// blind to the nodes, and nodes are drawn over edges: a label it puts under a
// node is lost.

import VGraph

extension SVGRenderQueries {

    static let endLabelWeight = FontWeight.bold

    /// DM Sans's capitals stand 0.7 em tall.
    private static let endLabelCapHeight = Attributes.Edge.endLabelFont.size * 0.7
    private static let endLabelMargin = 3.0
    private static let slideStep = 1.0
    private static let piecesPerCurve = 32

    static func endLabelRect(_ label: LabelData) -> VRect {
        let width = TextSizeEstimator.estimateWidth(text: label.text, font: Attributes.Edge.endLabelFont, weight: endLabelWeight)
        return VRect(
            x: label.position.x - width / 2 - endLabelMargin, y: label.position.y - endLabelCapHeight - endLabelMargin,
            width: width + 2 * endLabelMargin, height: endLabelCapHeight + 2 * endLabelMargin)
    }

    /// A label under a node moves inward along its edge, keeping its offset from
    /// the line, to the first place clear of every node. It stops at the middle,
    /// past which the other end's label lies; if nowhere before that is clear, it
    /// takes the place least covered.
    static func endLabel(at end: VEdgeEnd, of layout: EdgeLayoutData, clearOf nodes: [VRect]) -> LabelData? {
        guard let label = end == .to ? layout.headLabel : layout.tailLabel else { return nil }
        func covered(_ candidate: LabelData) -> Double {
            let box = endLabelRect(candidate)
            return nodes.reduce(0) { $0 + box.overlapArea(with: $1) }
        }
        guard covered(label) > 0 else { return label }
        let line = layout.drawnLine(piecesPerCurve: piecesPerCurve)
        let places = places(along: end == .to ? line.reversed() : line)
        guard let tip = places.first else { return label }
        let offset = tip.offset(of: label.position)
        let candidates = places.map { place in
            LabelData(
                text: label.text, position: place.point(at: offset), fontSize: label.fontSize, fontFamily: label.fontFamily)
        }
        return candidates.first { covered($0) == 0 } ?? candidates.min { covered($0) < covered($1) } ?? label
    }

    /// A point on a line and the way the line runs there.
    struct Place {
        let point: VPoint
        let direction: VPoint

        private var normal: VPoint { VPoint(x: -direction.y, y: direction.x) }

        /// How far `other` lies ahead along the line and to its side.
        func offset(of other: VPoint) -> VPoint {
            let delta = other - point
            return VPoint(
                x: delta.x * direction.x + delta.y * direction.y, y: delta.x * normal.x + delta.y * normal.y)
        }

        func point(at offset: VPoint) -> VPoint {
            point + direction * offset.x + normal * offset.y
        }
    }

    /// Places a step apart from the start of `line` up to its middle.
    private static func places(along line: [VPoint]) -> [Place] {
        let pieces = zip(line, line.dropFirst()).filter { $0.0 != $0.1 }
        let middle = pieces.reduce(0) { $0 + ($1.1 - $1.0).length } / 2
        var places: [Place] = []
        var walked = 0.0
        var next = 0.0
        for (start, end) in pieces {
            let length = (end - start).length
            let direction = (end - start) * (1 / length)
            while next <= min(walked + length, middle) {
                places.append(Place(point: start + direction * (next - walked), direction: direction))
                next += slideStep
            }
            walked += length
        }
        return places
    }
}
