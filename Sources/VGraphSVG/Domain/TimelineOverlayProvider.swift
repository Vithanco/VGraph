////
////  TimelineOverlayProvider.swift
////  VGraphSVG
////
////  Overlay for the Timeline notation. Replaces the boxed-node visual that
////  TimePoints used to have with an axis-and-guide treatment:
////
////    - A horizontal axis baseline connects all TimePoint X positions.
////    - A small filled dot sits at each TimePoint.
////    - The year label appears centered beneath the dot.
////    - A dashed vertical guide descends from each TimePoint to the diagram
////      bottom, visually anchoring events that share its alignGroup.
////
////  The provider also drops TimePoint nodes and sequence edges from the
////  standard render pipeline, since they're now drawn by this overlay.
////
////  Spec: Diagram Style Guide §02 / §05 / §11 — Timeline column-guide treatment.
////

import VGraph

public struct TimelineOverlayProvider: NotationOverlayProvider {

    public init() {}

    public var notationName: String { Notations.Timeline.id.id }

    // MARK: - Tokens
    //
    // Overlay-renderer internals. Not promoted to the global SemanticColor
    // catalog because they're consumed only here. Opacity is written as a
    // literal attribute rather than going through `VShapeStyle`, which derives
    // it from a colour's alpha — and SemanticColor doesn't model alpha today.

    private static let axisColor = SemanticColor(
        id: "timeline.axis", lightHex: "#5a564e", darkHex: "#a8a49a")
    private static let guideColor = SemanticColor(
        id: "timeline.guide", lightHex: "#5a564e", darkHex: "#a8a49a")
    private static let yearLabelColor = SemanticColor(
        id: "timeline.year", lightHex: "#18160f", darkHex: "#ecebe5")

    private static let labelFont = VFont(family: .dmSans, size: 12)

    // Per-mode opacities. Spec §03.
    private static let axisAlpha: (light: Double, dark: Double) = (0.50, 0.50)
    private static let guideAlpha: (light: Double, dark: Double) = (0.35, 0.30)

    // MARK: - Filters

    public func filterNodes(_ nodes: Set<Node>, graph: VGraph) -> Set<Node> {
        let tpType = Notations.Timeline.NodeTypes.timePoint
        return nodes.filter { node in
            // Keep nodes whose type is NOT TimePoint. Nodes with unknown type
            // (try? fails) default to "keep" — safer than silent dropping.
            (try? graph.nodeType(for: node)) != tpType
        }
    }

    public func filterEdges(_ edges: Set<Edge>, graph: VGraph) -> Set<Edge> {
        let sequenceType = Notations.Timeline.EdgeTypes.sequence
        return edges.filter { edge in
            guard let et = try? graph.edgeType(for: edge) else { return true }
            return et.id != sequenceType.id
        }
    }

    // MARK: - Bounds

    /// Leaves out the dots: they lie in their TimePoints' boxes, which count as
    /// nodes even though they are not drawn.
    public func boundsContributions(graph: VGraph) -> [VRect] {
        guard let layout = timelineLayout(graph: graph) else { return [] }
        let guides = layout.timepoints.flatMap {
            SVGRenderQueries.lineRects(
                along: [VPoint(x: $0.cx, y: layout.guideTop), VPoint(x: $0.cx, y: layout.guideBottom)], width: 1)
        }
        let axis =
            layout.axisEnds.map {
                SVGRenderQueries.lineRects(
                    along: [VPoint(x: $0.from, y: layout.axisY), VPoint(x: $0.to, y: layout.axisY)], width: 1)
            } ?? []
        let labels = layout.timepoints.map { tp in
            let width =
                tp.lines.map { TextSizeEstimator.estimateWidth(text: $0, font: Self.labelFont, weight: .medium) }.max() ?? 0
            return VRect(
                x: tp.cx - width / 2, y: layout.labelBaseline - Self.labelFont.size, width: width,
                height: Self.labelFont.size * 1.25 + Double(tp.lines.count - 1) * Self.lineHeight(of: tp))
        }
        return guides + axis + labels
    }

    // MARK: - Render slots

    /// Slot 1: dashed vertical guides descending from each TimePoint to the
    /// diagram bottom. Drawn beneath groups so they read as a structural
    /// backdrop, slightly muted where group fills cover them.
    public func renderBetweenDefsAndGroups(ctx: RenderContext) throws(VError) -> VSVGNode {
        guard let layout = timelineLayout(graph: ctx.graph) else { return .empty }
        let color = Self.guideColor.resolve(darkMode: ctx.darkMode)
        let alpha = ctx.darkMode ? Self.guideAlpha.dark : Self.guideAlpha.light

        // Spec §05.
        let guides: [VSVGNode] = layout.timepoints.map { tp in
            .element(
                .line,
                [
                    VSVGAttribute("x1", SVGBuilder.format(tp.cx)), VSVGAttribute("y1", SVGBuilder.format(layout.guideTop)),
                    VSVGAttribute("x2", SVGBuilder.format(tp.cx)), VSVGAttribute("y2", SVGBuilder.format(layout.guideBottom)),
                    VSVGAttribute("stroke", color.hexString), VSVGAttribute("stroke-width", "1"),
                    VSVGAttribute("stroke-opacity", SVGBuilder.format(alpha)),
                    VSVGAttribute("stroke-dasharray", "2,4"),
                ])
        }
        return .fragment(guides)
    }

    /// Slot 2: the axis baseline + anchor dots + year labels. Drawn above
    /// groups (so anchors read as the top-level coordinate system) and below
    /// edges.
    public func renderBetweenGroupsAndEdges(ctx: RenderContext) throws(VError) -> VSVGNode {
        guard let layout = timelineLayout(graph: ctx.graph) else { return .empty }
        let axisColor = Self.axisColor.resolve(darkMode: ctx.darkMode)
        let axisAlpha = ctx.darkMode ? Self.axisAlpha.dark : Self.axisAlpha.light
        let yearColor = Self.yearLabelColor.resolve(darkMode: ctx.darkMode)

        var children: [VSVGNode] = []

        if let axis = layout.axisEnds {
            children.append(
                .element(
                    .line,
                    [
                        VSVGAttribute("x1", SVGBuilder.format(axis.from)), VSVGAttribute("y1", SVGBuilder.format(layout.axisY)),
                        VSVGAttribute("x2", SVGBuilder.format(axis.to)), VSVGAttribute("y2", SVGBuilder.format(layout.axisY)),
                        VSVGAttribute("stroke", axisColor.hexString), VSVGAttribute("stroke-width", "1"),
                        VSVGAttribute("stroke-opacity", SVGBuilder.format(axisAlpha)),
                    ]))
        }

        for tp in layout.timepoints {
            // Dot (r=3, fully opaque token color — alpha applied via stroke-opacity equivalent).
            children.append(
                .element(
                    .circle,
                    [
                        VSVGAttribute("cx", SVGBuilder.format(tp.cx)), VSVGAttribute("cy", SVGBuilder.format(layout.axisY)),
                        VSVGAttribute("r", "3"), VSVGAttribute("fill", axisColor.hexString),
                        VSVGAttribute("fill-opacity", SVGBuilder.format(axisAlpha)),
                    ]))
            // Year label — 14px below the dot per spec, anchor middle, DM Sans 12/500.
            children.append(
                VSVGBuilder.multilineText(
                    at: VPoint(x: tp.cx, y: layout.labelBaseline), lines: tp.lines, font: Self.labelFont, color: yearColor,
                    lineHeight: Self.lineHeight(of: tp), fontWeight: .medium))
        }
        return .fragment(children)
    }

    // MARK: - Shared timepoint lookup

    private struct TimepointLayout {
        let timepoints: [TimePoint]
        let axisY: Double
        let bbBottom: Double

        var labelBaseline: Double { axisY + 22 }
        var guideTop: Double { axisY + 10 }
        var guideBottom: Double { bbBottom - 16 }

        /// Spec §06: a single TimePoint gets no baseline.
        var axisEnds: (from: Double, to: Double)? {
            guard timepoints.count > 1, let first = timepoints.first, let last = timepoints.last else { return nil }
            return (first.cx - 20, last.cx + 20)
        }
    }

    private struct TimePoint {
        let cx: Double
        let lines: [String]
    }

    private static func lineHeight(of timePoint: TimePoint) -> Double {
        TextSizeEstimator.lineHeight(lineCount: timePoint.lines.count, font: labelFont)
    }

    /// Not cached: cheap (≪1ms for typical graphs).
    private func timelineLayout(graph: VGraph) -> TimepointLayout? {
        let tpType = Notations.Timeline.NodeTypes.timePoint
        var rawPoints: [(cx: Double, cy: Double, lines: [String])] = []
        for node in graph.nodes {
            guard (try? graph.nodeType(for: node)) == tpType,
                let pos = try? graph.get(node: node, attribute: Attributes.Node.layoutedPos)
            else { continue }
            let label = (try? graph.get(node: node, attribute: Attributes.Node.label)) ?? ""
            let wrapped = (try? graph.get(node: node, attribute: Attributes.Node.wrappedText)) ?? []
            rawPoints.append((cx: pos.x, cy: pos.y, lines: wrapped.isEmpty ? [label] : wrapped))
        }
        guard !rawPoints.isEmpty else { return nil }

        // Sort by X so the baseline draws left-to-right.
        rawPoints.sort { $0.cx < $1.cx }

        // Spec §06: use median Y for the axis baseline (defensive against
        // unaligned timepoints). For correctly-aligned timelines, every cy
        // is identical and the median equals any element.
        let sortedYs = rawPoints.map { $0.cy }.sorted()
        let axisY = sortedYs[sortedYs.count / 2]

        let rootGrp = Group.root
        let bbBottom: Double =
            (try? graph.get(group: rootGrp, attribute: Attributes.Group.layoutedBounds))?.maxY
            ?? axisY

        let timepoints = rawPoints.map { TimePoint(cx: $0.cx, lines: $0.lines) }
        return TimepointLayout(timepoints: timepoints, axisY: axisY, bbBottom: bbBottom)
    }
}
