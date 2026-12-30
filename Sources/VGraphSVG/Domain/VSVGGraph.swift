import VGraph

public enum VSVGGraph {

    // MARK: - Nodes

    static func renderNodes(graph: VGraph, darkMode: Bool, interactive: Bool, keepSet: Set<Node>? = nil) throws(VError) -> VSVGNode {
        let traverser = GraphStructureTraverser<VSVGNode>(
            onEnterGroup: { (_: Group, _: VGraph, _: Int) throws(VError) -> VSVGNode in .empty },
            onExitGroup: { (_: Group, _: VGraph, _: Int) throws(VError) -> VSVGNode in .empty },
            onNode: { (node: Node, graph: VGraph, _: Int) throws(VError) -> VSVGNode in
                if let keep = keepSet, !keep.contains(node) { return .empty }
                guard let nodeBounds = SVGRenderQueries.nodeRect(node, in: graph) else { return .empty }
                let wrappedText = (try? graph.get(node: node, attribute: Attributes.Node.wrappedText)) ?? []
                let nodeTextSize = try? graph.get(node: node, attribute: Attributes.Node.nodeTextSize)
                let style: NodeStyleLayout =
                    (try? graph.get(node: node, attribute: Attributes.Node.style)) ?? NodeStyleLayout.bareText
                let font: VFont = graph.font(of: node)
                let content = try VSVGNodeLayout.render(
                    style: style, wrappedText: wrappedText, bounds: nodeBounds, font: font,
                    fontWeight: graph.fontWeight(of: node), nodeTextSize: nodeTextSize,
                    image: NodeImage(of: node, in: graph), darkMode: darkMode)
                let nodeClass =
                    SVGElementId.isFoldedGroup(node, in: graph)
                    ? "\(SVGElementId.nodeClass) \(SVGElementId.foldedGroupClass)" : SVGElementId.nodeClass
                // After the node so it sits above its background.
                let badge = VSVGURLBadge.render(
                    url: graph.url(of: .node(node)), center: VSVGURLBadge.center(onNode: nodeBounds), darkMode: darkMode)
                let corner =
                    interactive ? NodeImage.corner(of: style, in: nodeBounds, textSize: nodeTextSize, darkMode: darkMode) : .empty
                return VSVGBuilder.group(
                    id: SVGElementId.displayNode(node, in: graph), cssClass: nodeClass, children: [content, badge, corner]
                ).described(by: graph.description(of: .node(node)))
            },
            onEdge: { (_: Edge, _: VGraph) throws(VError) -> VSVGNode in .empty },
            combine: { .fragment($0) },
            order: .groupsFirst
        )
        return try traverser.traverse(graph)
    }

    // MARK: - Graph label

    static func renderGraphLabel(graph: VGraph, darkMode: Bool) -> VSVGNode {
        let rootGrp = Group.root
        guard let labelPos = try? graph.get(group: rootGrp, attribute: Attributes.Group.labelLayoutedPos),
            labelPos != VPoint.zero,
            let labelText = try? graph.get(group: rootGrp, attribute: Attributes.Group.label),
            !labelText.isEmpty
        else {
            return .empty
        }

        let font = graph.font(of: rootGrp)
        let color = SVGThemeColor.groupText(of: rootGrp, in: graph, darkMode: darkMode)

        let block = (try? graph.get(group: rootGrp, attribute: Attributes.Group.labelLayoutedSize)) ?? .zero
        let location = (try? graph.get(group: rootGrp, attribute: Attributes.Group.labelLocation)) ?? "b"
        return VSVGBuilder.text(
            x: labelPos.x, y: captionBaseline(center: labelPos, block: block, atTop: location == "t", font: font),
            content: labelText, font: font, color: color, anchor: "middle")
    }

    /// The exporter adds an empty line between the nodes and the caption, so
    /// Graphviz's block for it is two lines: the caption is the one away from
    /// the nodes, not the block's centre.
    static func captionBaseline(center: VPoint, block: VSize, atTop: Bool, font: VFont) -> Double {
        let lineHeight = font.size * 1.2
        let lineCenter =
            block.height <= 0
            ? center.y
            : atTop
                ? center.y - block.height / 2 + lineHeight / 2
                : center.y + block.height / 2 - lineHeight / 2
        return lineCenter + font.size * 0.35
    }

    // MARK: - Top-level composition

    /// Takes no `sourceVGL`: the envelope is spliced into the string by
    /// `VSVGRenderer.render`, which says why.
    public static func render<Logger: ForLogMessages>(
        graph: VGraph, darkMode: Bool = false, logger: Logger,
        overlayProviders: [String: NotationOverlayEntry] = NotationOverlayRegistry.default,
        interactive: Bool = false
    ) throws(VError) -> VSVGNode {
        let showWatermark = try graph.get(attribute: Attributes.Group.watermark)
        let icons = SVGRenderQueries.collectIcons(from: graph)
        let overlay = NotationOverlayRegistry.resolve(graph: graph, in: overlayProviders)

        let overlayRects = overlay?.boundsContributions(graph) ?? []
        var bounds = SVGRenderQueries.calculateBounds(graph: graph)
        for rect in overlayRects {
            bounds.include(rect)
        }
        let keptEdges = overlay.flatMap { overlay -> Set<Edge>? in
            let allEdges = Set(graph.edges)
            return SVGRenderQueries.keepSet(allEdges, filteredTo: overlay.filterEdges(allEdges, graph))
        }
        let nodeRects = SVGRenderQueries.collectNodeRects(graph: graph)
        let edgeLayouts = SVGRenderQueries.edgeLayouts(in: graph, keepSet: keptEdges)
        let watermark =
            showWatermark
            ? WatermarkRenderer.placement(
                in: VRect(minX: bounds.minX, minY: bounds.minY, maxX: bounds.maxX, maxY: bounds.maxY),
                avoiding: nodeRects
                    + SVGRenderQueries.collectEdgeRects(
                        graph: graph, layouts: edgeLayouts, nodes: nodeRects, keepSet: keptEdges)
                    + SVGRenderQueries.collectNodeAndGroupBadgeRects(graph: graph)
                    + SVGRenderQueries.collectGroupBorderRects(graph: graph)
                    + SVGRenderQueries.collectGroupLabelRects(graph: graph) + overlayRects)
            : nil
        if let watermark {
            bounds.include(watermark)
        }

        let ctx = RenderContext(
            graph: graph, darkMode: darkMode, overlay: overlay, interactive: interactive)
        var content: [VSVGNode] = []

        content.append(VSVGDefs.render(icons: icons, includeWatermark: showWatermark, darkMode: darkMode))

        // The handle rules ship *inside* the SVG, not in the editor's stylesheet:
        // an exported file carrying handles but not the rule that hides them
        // would show them permanently (ADR-0021).
        let rules =
            try SVGHoverStyles.rules(graph: graph) + (overlay?.hoverStyleRules(graph) ?? "")
            + (interactive ? SVGHoverStyles.edgeEndRules + SVGHoverStyles.imageRules : "")
        content.append(rules.isEmpty ? .empty : VSVGBuilder.style(css: rules))

        content.append(try overlay?.renderBetweenDefsAndGroups(ctx) ?? .empty)
        content.append(try VSVGGroup.render(graph: graph, darkMode: darkMode))
        content.append(try overlay?.renderBetweenGroupsAndEdges(ctx) ?? .empty)

        content.append(
            VSVGEdge.render(
                graph: graph, darkMode: darkMode, logger: logger, keepSet: keptEdges, layouts: edgeLayouts,
                nodes: nodeRects, interactive: ctx.interactive))
        content.append(try overlay?.renderBetweenEdgesAndNodes(ctx) ?? .empty)
        content.append(try renderNodesPass(ctx: ctx, darkMode: darkMode))
        content.append(try overlay?.renderBetweenNodesAndLabel(ctx) ?? .empty)

        content.append(renderGraphLabel(graph: graph, darkMode: darkMode))

        content.append(watermark.map { WatermarkRenderer.render(at: $0) } ?? .empty)

        // The bounds are Graphviz's box, which already holds whole nodes, edges and
        // the caption; the margin only has to clear what is drawn past it, such as
        // stacked shadows (about 12) and link badges.
        let padding = 20.0
        let viewBoxX = bounds.minX - padding
        let viewBoxY = bounds.minY - padding
        let viewBoxWidth = (bounds.maxX - bounds.minX) + 2 * padding
        let viewBoxHeight = (bounds.maxY - bounds.minY) + 2 * padding

        // Raw interpolation, not SVGBuilder.format — see
        // svgDimensionsKeepRawDoubleFormattingUnlikeInnerCoordinates.
        var attributes = [
            VSVGAttribute("width", "\(viewBoxWidth)"),
            VSVGAttribute("height", "\(viewBoxHeight)"),
            VSVGAttribute("viewBox", "\(viewBoxX) \(viewBoxY) \(viewBoxWidth) \(viewBoxHeight)"),
            VSVGAttribute("xmlns", "http://www.w3.org/2000/svg"),
        ]
        if darkMode {
            attributes.append(VSVGAttribute("data-theme", "dark"))
        }

        return .element(.svg, attributes, content)
    }

    private static func renderNodesPass(ctx: RenderContext, darkMode: Bool) throws(VError) -> VSVGNode {
        guard let overlay = ctx.overlay else {
            return try renderNodes(graph: ctx.graph, darkMode: darkMode, interactive: ctx.interactive)
        }
        let allNodes = Set(ctx.graph.nodes)
        let kept = SVGRenderQueries.keepSet(allNodes, filteredTo: overlay.filterNodes(allNodes, ctx.graph))
        return try renderNodes(graph: ctx.graph, darkMode: darkMode, interactive: ctx.interactive, keepSet: kept)
    }
}
