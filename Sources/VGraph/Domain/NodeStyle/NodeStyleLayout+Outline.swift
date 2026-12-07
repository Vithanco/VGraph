extension NodeStyleLayout {
    /// The rectangles of this layout's parts that paint an area: backgrounds and
    /// borders. Text and icons are not outline: an edge ends at what encloses them.
    public func outline(in bounds: VRect, textSize: VSize?) -> [VRect] {
        parts(in: bounds, textSize: textSize).compactMap { placed -> VRect? in
            switch placed.part {
            case .background(.clear):
                return nil
            case .background:
                return placed.bounds
            case .drawing(.frame), .drawing(.dashedFrame), .drawing(.stackedShadow), .drawing(.circleBorder),
                .drawing(.categoryHeader):
                return placed.bounds
            case .drawing:
                return nil
            }
        }
    }
}
