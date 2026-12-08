/// Graphviz ends an edge on the box it was given for a node. A node that does not
/// fill its box — a short type chip leaves the box's top unfilled beside it — would
/// leave a gap, so the end is carried on along its own direction to what is drawn.
extension EdgeLayoutData {
    public func meeting(tailOutline: [VRect], headOutline: [VRect]) -> EdgeLayoutData {
        guard splinePoints.count >= 2 else { return self }
        var points = splinePoints
        var head = arrowHead
        var tail = arrowTail

        let last = points.count - 1
        if let shift = Self.shift(end: points[last], before: points[last - 1], mark: head?.shape, outline: headOutline) {
            points[last] = points[last] + shift
            points[last - 1] = points[last - 1] + shift
            head = head.map { ArrowHeadData(shape: $0.shape.translated(by: shift), color: $0.color) }
        }
        if let shift = Self.shift(end: points[0], before: points[1], mark: tail?.shape, outline: tailOutline) {
            points[0] = points[0] + shift
            points[1] = points[1] + shift
            tail = tail.map { ArrowHeadData(shape: $0.shape.translated(by: shift), color: $0.color) }
        }

        return EdgeLayoutData(
            splinePoints: points, arrowHead: head, arrowTail: tail, color: color, style: style, penwidth: penwidth,
            label: label, headLabel: headLabel, tailLabel: tailLabel)
    }

    /// How far the end, or the tip of the mark drawn on it, must move to touch
    /// `outline`; nil when it already does, or never would.
    private static func shift(end: VPoint, before: VPoint, mark: Shape?, outline: [VRect]) -> VPoint? {
        guard !outline.isEmpty, let inward = unit(end - before) else { return nil }
        let tip = mark.map { tipOf($0, drawnAt: end, pointing: inward) } ?? end
        // Graphviz ends an edge outside the node's pen, half a point beyond the box;
        // a gap that small is its margin, not something the node left undrawn.
        let tolerance = 1.0
        let touches = outline.contains { rect in
            tip.x >= rect.minX - tolerance && tip.x <= rect.maxX + tolerance
                && tip.y >= rect.minY - tolerance && tip.y <= rect.maxY + tolerance
        }
        guard !touches,
            let distance = outline.compactMap({ entryDistance(from: tip, along: inward, into: $0) }).min()
        else { return nil }
        return VPoint(x: inward.x * distance, y: inward.y * distance)
    }

    private static func tipOf(_ mark: Shape, drawnAt end: VPoint, pointing direction: VPoint) -> VPoint {
        switch mark {
        case .polygon(let points):
            return points.first ?? end
        case .circle(let center, let radius):
            return VPoint(x: center.x + direction.x * radius, y: center.y + direction.y * radius)
        case .ellipse, .spline:
            return end
        }
    }

    private static func unit(_ vector: VPoint) -> VPoint? {
        let length = (vector.x * vector.x + vector.y * vector.y).squareRoot()
        guard length > 0.001 else { return nil }
        return VPoint(x: vector.x / length, y: vector.y / length)
    }

    /// Where a ray from `origin` first enters `rect`: the slab method.
    private static func entryDistance(from origin: VPoint, along direction: VPoint, into rect: VRect) -> Double? {
        var near = 0.0
        var far = Double.infinity
        let axes = [
            (origin.x, direction.x, rect.minX, rect.maxX),
            (origin.y, direction.y, rect.minY, rect.maxY),
        ]
        for (start, step, low, high) in axes {
            if abs(step) < 1e-9 {
                if start < low || start > high { return nil }
                continue
            }
            let a = (low - start) / step
            let b = (high - start) / step
            near = max(near, min(a, b))
            far = min(far, max(a, b))
        }
        return near <= far ? near : nil
    }
}

extension Shape {
    fileprivate func translated(by offset: VPoint) -> Shape {
        switch self {
        case .circle(let center, let radius):
            return .circle(center: center + offset, radius: radius)
        case .ellipse(let center, let radiusX, let radiusY):
            return .ellipse(center: center + offset, radiusX: radiusX, radiusY: radiusY)
        case .polygon(let points):
            return .polygon(points: points.map { $0 + offset })
        case .spline(let controlPoints):
            return .spline(controlPoints: controlPoints.map { $0 + offset })
        }
    }
}
