import VGraph

/// A [[Loop marker]].
struct LoopMarkerDrawing {
    static let size = 40.0

    static func box(around center: VPoint) -> VRect {
        VRect(center: center, size: VSize(width: size, height: size))
    }

    let id: String
    let center: VPoint
    let clockwise: Bool
    let text: String
    let note: String?

    /// `background` hides a line the marker sits on.
    func svg(color: VColor, background: VColor? = nil) -> VSVGNode {
        let size = Self.size
        let r = size * 0.43
        let sw = size * 0.055
        let ah = sw * 4.2
        let aw = sw * 3.2
        let stroke = color.hexString
        let cx = center.x
        let cy = center.y

        let sx = cx + (clockwise ? 1 : -1) * r * 0.8660254037844387
        let sy = cy + r * 0.5
        let ex = cx
        let ey = cy - r

        // Tangent at top: CW → (1,0) so rotate −90°; CCW → (−1,0) so rotate +90°.
        let arrowRotDeg = clockwise ? -90.0 : 90.0
        let arrowTx = clockwise ? ex + ah : ex - ah

        // The whole circle and not just the thin arc is hoverable: the arc itself
        // is `fill="none"` and would ignore the centre.
        let hitDisc: VSVGNode = .element(
            .circle,
            [
                VSVGAttribute("cx", "\(cx)"), VSVGAttribute("cy", "\(cy)"),
                VSVGAttribute("r", "\(background == nil ? r : size * 0.55)"),
                VSVGAttribute("fill", background?.hexString ?? "transparent"), VSVGAttribute("pointer-events", "all"),
            ])
        let arc: VSVGNode = .element(
            .path,
            [
                VSVGAttribute("d", "M \(sx),\(sy) A \(r),\(r) 0 1,\(clockwise ? 1 : 0) \(ex),\(ey)"),
                VSVGAttribute("fill", "none"), VSVGAttribute("stroke", stroke),
                VSVGAttribute("stroke-width", "\(sw)"), VSVGAttribute("stroke-linecap", "round"),
            ])
        let arrow: VSVGNode = .element(
            .g,
            [VSVGAttribute("transform", "translate(\(arrowTx),\(ey)) rotate(\(arrowRotDeg))")],
            [
                .element(
                    .path,
                    [
                        VSVGAttribute("d", "M 0,0 L \(-aw / 2),\(-ah) L \(aw / 2),\(-ah) Z"),
                        VSVGAttribute("fill", stroke),
                    ])
            ])
        // Its own font-family, not `VFont.svgName`: the marker asks for bare
        // "DM Sans, sans-serif" where node labels quote the family.
        let label: VSVGNode = .element(
            .text,
            [
                VSVGAttribute("x", "\(cx)"), VSVGAttribute("y", "\(cy + size * 0.16)"),
                VSVGAttribute("text-anchor", "middle"),
                VSVGAttribute("font-family", "DM Sans, sans-serif"),
                VSVGAttribute("font-size", "\(size * 0.44)"), VSVGAttribute("font-weight", "800"),
                VSVGAttribute("fill", stroke),
            ],
            [.text(text)])

        return .element(
            .g,
            [VSVGAttribute("id", id), VSVGAttribute("class", "loop-indicator")],
            (note.map { [VSVGNode.element(.title, [], [.text($0)])] } ?? []) + [hitDisc, arc, arrow, label])
    }
}
