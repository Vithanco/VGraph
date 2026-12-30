/// The same margin as in an automatic layout.
private let margin = 8.0
private let labelHeight = NodeStyleConstants.groupLabelInset.y + 12

extension VGraph {
    /// The frame each group needs to hold its nodes, its groups and its label. Only
    /// for a [[Manual layout]]: elsewhere the engine keeps groups apart, so it says
    /// how large they are.
    func groupFrames(around boxes: [Node: VRect]) -> [Group: VRect] {
        var frames: [Group: VRect] = [:]
        @discardableResult
        func frame(_ group: Group) -> VRect? {
            guard let (groups, nodes) = try? directContent(of: group) else { return nil }
            let held = nodes.compactMap { boxes[$0] } + groups.compactMap { frame($0) }
            guard group != .root, let content = VRect(around: held) else { return nil }
            let framed = framing(content, label: label(of: .group(group)) ?? "")
            frames[group] = framed
            return framed
        }
        frame(.root)
        return frames
    }
}

private func framing(_ content: VRect, label: String) -> VRect {
    let top = label.isEmpty ? margin : labelHeight
    let labelWidth =
        label.isEmpty ? 0 : UppercaseLabelStyle.groupLabel.width(of: label) + 2 * NodeStyleConstants.groupLabelInset.x
    return VRect(
        x: content.minX - margin, y: content.minY - top, width: max(content.width + 2 * margin, labelWidth),
        height: content.height + top + margin)
}

extension VRect {
    init?(around rects: [VRect]) {
        guard let first = rects.first else { return nil }
        self = rects.dropFirst().reduce(first) { $0.union($1) }
    }

    func union(_ other: VRect) -> VRect {
        VRect(
            minX: min(minX, other.minX), minY: min(minY, other.minY), maxX: max(maxX, other.maxX),
            maxY: max(maxY, other.maxY))
    }

    func moved(by offset: VPoint) -> VRect { VRect(origin: origin + offset, size: size) }
}
