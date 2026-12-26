extension EdgeLayoutData {
    /// The line the control points draw, as short straight pieces from end to end;
    /// points that are not 3n+1 control points are taken as the line itself.
    public func drawnLine(piecesPerCurve: Int = 24) -> [VPoint] {
        guard splinePoints.count >= 4, (splinePoints.count - 1) % 3 == 0 else { return splinePoints }
        let curves = stride(from: 0, to: splinePoints.count - 1, by: 3).flatMap { i in
            (1...piecesPerCurve).map { step in
                VPoint.bezier(
                    splinePoints[i], splinePoints[i + 1], splinePoints[i + 2], splinePoints[i + 3],
                    at: Double(step) / Double(piecesPerCurve))
            }
        }
        return [splinePoints[0]] + curves
    }
}

extension VPoint {
    public static func bezier(_ p0: VPoint, _ p1: VPoint, _ p2: VPoint, _ p3: VPoint, at t: Double) -> VPoint {
        let u = 1 - t
        return p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t)
    }
}
