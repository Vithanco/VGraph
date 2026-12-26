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
        let positions = drawnLine().map(across)
        var turns = 0
        var heading = 0.0
        for (from, to) in zip(positions, positions.dropFirst()) where abs(to - from) > steady {
            let step: Double = to > from ? 1 : -1
            if heading != 0 && step != heading { turns += 1 }
            heading = step
        }
        return turns
    }
}
