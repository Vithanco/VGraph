/// One thing a node style draws, and where.
public struct PlacedNodePart {
    public let part: NodePart
    public let bounds: VRect
}

public enum NodePart {
    /// The fill behind a layout's content.
    case background(NodeBackground)
    /// A layout that draws itself rather than arranging others: never `padded`,
    /// `background`, `sized`, `vertical`, `horizontal` or `overlay`.
    case drawing(NodeStyleLayout)
}

extension NodeStyleLayout {
    /// Everything this layout draws in `bounds`, in drawing order. The renderer
    /// draws these and an edge ends on them (`outline`), so the two cannot disagree
    /// about where a part of a node is.
    public func parts(in bounds: VRect, textSize: VSize?) -> [PlacedNodePart] {
        switch self {
        case .padded(let insets, let inner):
            return inner.parts(
                in: VRect(
                    x: bounds.x + insets.left, y: bounds.y + insets.top,
                    width: bounds.width - insets.left - insets.right,
                    height: bounds.height - insets.top - insets.bottom),
                textSize: textSize)

        case .background(let background, let inner):
            return [PlacedNodePart(part: .background(background), bounds: bounds)]
                + inner.parts(in: bounds, textSize: textSize)

        case .sized(let multiplier, let inner):
            return inner.parts(
                in: VRect(x: bounds.x, y: bounds.y, width: bounds.width * multiplier, height: bounds.height * multiplier),
                textSize: textSize)

        case .overlay(let base, let overlay):
            return base.parts(in: bounds, textSize: textSize) + overlay.parts(in: bounds, textSize: textSize)

        case .vertical(let layouts, let spacing):
            let stackText = textSize ?? fallbackTextSize()
            var y = bounds.y
            return layouts.flatMap { layout -> [PlacedNodePart] in
                let height = layout.size(aroundText: stackText).height
                defer { y += height + spacing }
                return layout.parts(in: VRect(x: bounds.x, y: y, width: bounds.width, height: height), textSize: textSize)
            }

        case .horizontal(let layouts, let spacing):
            let rowText = textSize ?? fallbackTextSize()
            var x = bounds.x
            return layouts.flatMap { layout -> [PlacedNodePart] in
                let width = layout.size(aroundText: rowText).width
                defer { x += width + spacing }
                return layout.parts(in: VRect(x: x, y: bounds.y, width: width, height: bounds.height), textSize: textSize)
            }

        case .image(let size):
            // A caption wider than the image leaves it in the middle.
            let frame = VRect(x: bounds.midX - size.width / 2, y: bounds.y, width: size.width, height: size.height)
            return [PlacedNodePart(part: .drawing(self), bounds: frame)]

        case .categoryHeader, .frame, .circleBorder, .icon, .nodeText, .empty, .accentBar, .underline, .typeLabel,
            .typeBadge, .dashedFrame, .italicNodeText, .subtitleText, .pillBadge, .stackedShadow, .circleContent:
            return [PlacedNodePart(part: .drawing(self), bounds: bounds)]
        }
    }

    /// Always `.zero` today, and deliberately kept: real text size comes from
    /// `NodeTextDimensionStep` via `Attributes.Node.nodeTextSize`, and the font
    /// is not in the layout, so `.nodeText` has nothing to measure with. The walk
    /// stays as the seam a future in-layout measurement would fill in.
    func fallbackTextSize() -> VSize {
        switch self {
        case .nodeText:
            return .zero
        case .padded(_, let innerLayout), .background(_, let innerLayout), .sized(_, let innerLayout):
            return innerLayout.fallbackTextSize()
        case .vertical(let layouts, _), .horizontal(let layouts, _):
            for innerLayout in layouts {
                let size = innerLayout.fallbackTextSize()
                if size != .zero { return size }
            }
            return .zero
        case .overlay(let base, _):
            return base.fallbackTextSize()
        default:
            return .zero
        }
    }
}
