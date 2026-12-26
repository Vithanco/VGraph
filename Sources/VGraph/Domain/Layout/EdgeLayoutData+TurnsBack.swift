extension EdgeLayoutData {
    /// How often the line reverses across the ranks, as one does that winds
    /// around the labels in its way. Moves under `steady` between samples are
    /// left out, so that a wobble of a point or two is not a turn. A radial
    /// layout has no ranks.
    public func turnsBack(in direction: LayoutDirection) -> Int {
        let steady = 0.3
        let across: (VPoint) -> Double
        switch direction {
        case .topToBottom, .bottomToTop: across = { $0.x }
        case .leftToRight, .rightToLeft, .bothSides: across = { $0.y }
        case .radial: return 0
        }
        let positions = sampled().map(across)
        var turns = 0
        var heading = 0.0
        for (from, to) in zip(positions, positions.dropFirst()) where abs(to - from) > steady {
            let step: Double = to > from ? 1 : -1
            if heading != 0 && step != heading { turns += 1 }
            heading = step
        }
        return turns
    }

    private func sampled(perSegment samples: Int = 24) -> [VPoint] {
        guard let last = splinePoints.last, splinePoints.count >= 4 else { return splinePoints }
        var points: [VPoint] = []
        for start in stride(from: 0, to: splinePoints.count - 3, by: 3) {
            let (a, b, c, d) = (splinePoints[start], splinePoints[start + 1], splinePoints[start + 2], splinePoints[start + 3])
            for sample in 0..<samples {
                let t = Double(sample) / Double(samples)
                let u = 1 - t
                let (wa, wb, wc, wd) = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t)
                points.append(
                    VPoint(x: wa * a.x + wb * b.x + wc * c.x + wd * d.x, y: wa * a.y + wb * b.y + wc * c.y + wd * d.y))
            }
        }
        return points + [last]
    }
}
