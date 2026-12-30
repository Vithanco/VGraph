import VGraph

/// What an [[Image]] node shows: the image, or the box that says which one is missing.
public struct NodeImage: Sendable {
    public static let none = NodeImage(data: "", address: nil)

    private static let missingIconSize = 24.0
    private static let nameFont = VFont(family: .dmSans, size: 9)
    private static let cornerRadius = 5.0

    let data: String
    let address: ImageAddress?

    private init(data: String, address: ImageAddress?) {
        self.data = data
        self.address = address
    }

    init(of node: Node, in graph: VGraph) {
        self.init(
            data: (try? graph.get(node: node, attribute: Attributes.Node.imageData)) ?? "",
            address: graph.imageAddress(of: node))
    }

    func render(in frame: VRect, darkMode: Bool) -> VSVGNode {
        data.isEmpty ? missing(in: frame, darkMode: darkMode) : shown(in: frame)
    }

    /// As an image and never as markup, so nothing in an SVG file runs. The corners
    /// are cut in CSS, which a program without it leaves square.
    private func shown(in frame: VRect) -> VSVGNode {
        .element(
            .image,
            [
                VSVGAttribute("x", VSVGBuilder.number(frame.x)), VSVGAttribute("y", VSVGBuilder.number(frame.y)),
                VSVGAttribute("width", VSVGBuilder.number(frame.width)), VSVGAttribute("height", VSVGBuilder.number(frame.height)),
                VSVGAttribute("href", data),
                VSVGAttribute("style", "clip-path:inset(0 round \(VSVGBuilder.number(NodeStyleConstants.cornerRadius))px)"),
                VSVGAttribute(SVGElementId.imageAttribute, address?.written ?? ""),
            ])
    }

    private func missing(in frame: VRect, darkMode: Bool) -> VSVGNode {
        let ink = SemanticColor.ink2.resolve(darkMode: darkMode)
        let name = address?.name ?? ""
        let nameFits =
            !name.isEmpty && frame.height >= 56
            && TextSizeEstimator.estimateWidth(text: name, font: Self.nameFont) <= frame.width - 12
        let iconFits = min(frame.width, frame.height) >= Self.missingIconSize + 8
        let box = VSVGBuilder.rect(
            x: frame.x + 0.5, y: frame.y + 0.5, width: frame.width - 1, height: frame.height - 1, rx: NodeStyleConstants.cornerRadius,
            style: VShapeStyle(
                fill: SemanticColor.page.resolve(darkMode: darkMode), stroke: ink, strokeWidth: 1, strokeDashArray: "4,3"))
        let icon =
            iconFits
            ? IconRenderer.renderWithReference(
                name: "image", color: ink, size: Self.missingIconSize, centerX: frame.midX, centerY: frame.midY - (nameFits ? 10 : 0))
            : .empty
        let label =
            nameFits
            ? VSVGBuilder.text(x: frame.midX, y: frame.midY + 18, content: name, font: Self.nameFont, color: ink, anchor: "middle")
            : .empty
        return VSVGBuilder.group(cssClass: SVGElementId.missingImageClass, children: [box, icon, label])
    }

    /// What the editor resizes the image by.
    static func corner(of style: NodeStyleLayout, in node: VRect, textSize: VSize?, darkMode: Bool) -> VSVGNode {
        let frames = style.parts(in: node, textSize: textSize).compactMap { placed -> VRect? in
            guard case .drawing(.image) = placed.part else { return nil }
            return placed.bounds
        }
        guard let frame = frames.first else { return .empty }
        return .element(
            .circle,
            [
                VSVGAttribute("class", SVGElementId.imageCornerClass),
                VSVGAttribute("cx", VSVGBuilder.number(frame.maxX)), VSVGAttribute("cy", VSVGBuilder.number(frame.maxY)),
                VSVGAttribute("r", VSVGBuilder.number(cornerRadius)),
                VSVGAttribute("fill", SemanticColor.edgeEndFill.resolve(darkMode: darkMode).hexString),
                VSVGAttribute("stroke", SemanticColor.edgeBold.resolve(darkMode: darkMode).hexString),
                VSVGAttribute("stroke-width", "1.5"),
            ])
    }
}
