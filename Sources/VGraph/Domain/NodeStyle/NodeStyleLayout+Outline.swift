extension NodeStyleLayout {
    /// The rectangles of this layout's parts that paint an area: backgrounds and
    /// borders. Text and icons are not outline: an edge ends at what encloses them.
    public func outline(in bounds: VRect, textSize: VSize?) -> [VRect] {
        // A caption has no box around it, and a line may come from below.
        let captioned = walk { layout -> Bool? in
            if case .image = layout { return true }
            return nil
        }
        return parts(in: bounds, textSize: textSize).compactMap { placed -> VRect? in
            switch placed.part {
            case .background(.clear):
                return nil
            case .background:
                return placed.bounds
            case .drawing(.frame), .drawing(.dashedFrame), .drawing(.stackedShadow), .drawing(.circleBorder),
                .drawing(.categoryHeader), .drawing(.image):
                return placed.bounds
            case .drawing(.nodeText):
                return captioned == true ? placed.bounds : nil
            case .drawing:
                return nil
            }
        }
    }
}
