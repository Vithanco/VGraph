import VGraph

public struct DotExporter: ForExportAGraph {
    /// Maps attribute ids to their Graphviz DOT attribute names.
    /// We align with Graphviz naming conventions where possible.
    private static let graphvizNames: [Attribute.Id: String] = [
        // Node attributes
        Attributes.Node.margin.id: "margin",
        Attributes.Node.description.id: "tooltip",
        Attributes.Node.width.id: "width",
        Attributes.Node.height.id: "height",
        Attributes.Node.fixedsize.id: "fixedsize",
        Attributes.Node.fontname.id: "fontname",
        Attributes.Node.fontsize.id: "fontsize",
        Attributes.Node.wrappedText.id: "label",
        Attributes.Node.shape.id: "shape",
        // Edge attributes
        Attributes.Edge.label.id: "label",
        Attributes.Edge.color.id: "color",
        Attributes.Edge.arrowHead.id: "arrowhead",
        Attributes.Edge.arrowTail.id: "arrowtail",
        Attributes.Edge.headLabel.id: "headlabel",
        Attributes.Edge.tailLabel.id: "taillabel",
        Attributes.Edge.fontname.id: "fontname",
        Attributes.Edge.fontsize.id: "fontsize",
        Attributes.Edge.penwidth.id: "penwidth",
        Attributes.Edge.style.id: "style",
        Attributes.Edge.dir.id: "dir",
        Attributes.Edge.weight.id: "weight",
        Attributes.Edge.constraint.id: "constraint",
        Attributes.Edge.len.id: "len",
        Attributes.Edge.labelangle.id: "labelangle",
        Attributes.Edge.labeldistance.id: "labeldistance",
        // Group attributes
        Attributes.Group.label.id: "label",
        Attributes.Group.fontname.id: "fontname",
        Attributes.Group.fontsize.id: "fontsize",
        Attributes.Group.labelLocation.id: "labelloc",
        Attributes.Group.splines.id: "splines",
        Attributes.Group.ratio.id: "ratio",
        Attributes.Group.fontcolor.id: "fontcolor",
        Attributes.Group.backgroundColor.id: "bgcolor",
        Attributes.Group.border.id: "border",
        Attributes.Group.layoutDirection.id: "rankdir",
        Attributes.Group.style.id: "style",
        Attributes.Group.labeljust.id: "labeljust",
        Attributes.Group.overlap.id: "overlap",
        Attributes.Group.sep.id: "sep",
    ]

    /// What Graphviz assumes when DOT says nothing, in VGraph's spelling, where
    /// VGraph's own default differs. DOT carries what VGraph resolves, not just
    /// what was set: a value equal to VGraph's default is not stored (ADR-0030),
    /// and Graphviz has defaults of its own.
    private static let graphvizAssumes: [Attribute.Id: String] = [
        Attributes.Node.fontname.id: "Times-Roman",
        Attributes.Node.fontsize.id: "14",
        Attributes.Node.shape.id: "ellipse",
        Attributes.Edge.fontname.id: "Times-Roman",
        Attributes.Edge.fontsize.id: "14",
        Attributes.Group.fontname.id: "Times-Roman",
    ]

    private let forLayout: Bool

    /// Any other Graphviz cannot ask `LabelWidths`, so it needs fonts it knows.
    public init(forLayout: Bool = false) {
        self.forLayout = forLayout
    }

    /// The values set along the element's chain, then any other translated
    /// value whose resolution Graphviz would not assume. Display values are
    /// written only when set: "not computed" is not "computed as nothing".
    private func translated(
        _ explicit: [Attribute.Id: String], target: AttributeTarget, graph: VGraph,
        resolve: (AttributeDefinition) -> String?
    ) -> [(Attribute.Id, String)] {
        var result: [(Attribute.Id, String)] = []
        for (id, value) in explicit where Self.graphvizNames[id] != nil {
            guard graph.attributeDefinitions[id]?.target == target else { continue }
            result.append((id, value))
        }
        var extra: [(Attribute.Id, String)] = []
        for (id, _) in Self.graphvizNames where explicit[id] == nil {
            guard let definition = graph.attributeDefinitions[id], definition.target == target,
                definition.category != .computed,
                let value = resolve(definition), !value.isEmpty,
                !Self.same(value, Self.graphvizAssumes[id] ?? definition.defaultValue)
            else { continue }
            extra.append((id, value))
        }
        return result + extra.sorted { $0.0.description < $1.0.description }
    }

    private static func same(_ a: String, _ b: String) -> Bool {
        if let x = Double(a), let y = Double(b) { return x == y }
        return a.lowercased() == b.lowercased()
    }

    /// Pad a label string with an extra `\n` on the side facing the graph content,
    /// so Graphviz allocates an extra line of vertical space between the label and nodes.
    private func paddedLabel(_ label: String, labelloc: String) -> String {
        guard labelloc == "t" else {
            return "\n\(label)"  // padding above → pushes nodes away
        }
        return "\(label)\n"  // padding below → pushes nodes away
    }

    private func formatGroupAttributes(_ attributes: [(Attribute.Id, String)]) -> String {
        var result = ""

        for (attrId, value) in attributes {
            guard let graphvizName = Self.graphvizNames[attrId] else {
                continue
            }

            result += "\t\t\(graphvizName)=\(DotText.quoted(graphvizSpelling(name: graphvizName, value: value)));\n"
        }

        return result
    }

    func formatNode(_ node: Node, in graph: VGraph) throws(VError) -> String {
        let attributes = try formatAttributes(graph: graph, node: node)
        let name = DotText.quoted(node.id)
        guard attributes.isEmpty else {
            return "\t\(name) [\(attributes)];\n"
        }
        return "\t\(name);\n"
    }

    /// Emits `id="..."` so the layout engine can key returned layout data by
    /// the model's edge id, avoiding any reliance on edge iteration order.
    private func formatEdge(_ edge: Edge, in graph: VGraph, reversed: Bool) throws(VError) -> String {
        let attributes = try formatAttributes(graph: graph, edge: edge, reversed: reversed)
        let idAttr = "id=\(DotText.quoted(edge.id.description))"
        let combined = attributes.isEmpty ? idAttr : "\(idAttr), \(attributes)"
        let (tail, head) = reversed ? (edge.to, edge.from) : (edge.from, edge.to)
        return "\t\(DotText.quoted(tail.id)) -> \(DotText.quoted(head.id)) [\(combined)];\n"
    }

    public func export(graph: VGraph) throws(VError) -> String {
        try export(graph: graph, reversed: graph.edgesGivenReversed)
    }

    func export(graph: VGraph, reversed: Set<Edge.Id>) throws(VError) -> String {
        let graphName: String = try graph.get(graphAttribute: Attributes.Group.label)
        let nameClause = graphName.isEmpty ? "" : " " + DotText.quoted(graphName)
        var dotFile = "digraph\(nameClause) {\n"

        let graphAttrs = formatGraphAttributes(graph: graph)
        dotFile += graphAttrs

        // Emit label with padding newline for spacing between graph title and nodes.
        // Root graph default labelloc is "b" (bottom).
        if !graphName.isEmpty {
            let attrs = graph.graphAttributes()
            let labelloc = attrs[Attributes.Group.labelLocation.id] ?? "b"
            dotFile += "\tlabel=\(DotText.quoted(paddedLabel(graphName, labelloc: labelloc)));\n"
        }

        if !graphAttrs.isEmpty {
            dotFile += "\n"
        }

        // Collect align groups early — we need to know if newrank=true is required
        let alignGroups = try collectAlignGroups(graph: graph)
        let hasAlignGroups = alignGroups.values.contains { $0.count >= 2 }
        if hasAlignGroups {
            dotFile += "\tnewrank=true;\n\n"
        }

        // Inject engine-specific attributes for non-dot layout engines (neato, fdp, etc.)
        // Only use defaults if not explicitly set by the notation
        if graph.layoutEngineName != "dot" {
            let overlap: String = (try? graph.get(graphAttribute: Attributes.Group.overlap)) ?? ""
            let sep: String = (try? graph.get(graphAttribute: Attributes.Group.sep)) ?? ""

            dotFile += graph.isLaidOutByHand ? Self.keepingPositions : "\toverlap=\(DotText.quoted(overlap.isEmpty ? "false" : overlap));\n"
            dotFile += "\tsep=\(DotText.quoted(sep.isEmpty ? "+25" : sep));\n"
            if let lines = graph.linesOfItsOwn { dotFile += "\tsplines=\(DotText.quoted(lines));\n" }
            dotFile += "\n"
        }

        let traverser = GraphStructureTraverser.forStringOutput(
            onEnterGroup: { [self] (group: Group, graph: VGraph, _: Int) throws(VError) -> String in
                var result = "\tsubgraph \(DotText.quoted("cluster_\(group.id)")) {\n"
                var explicit = graph.attributes(group: group)
                // A detailed node's title is its node label; Graphviz needs it to reserve room.
                if graph.isDetailed(group), let label = graph.label(of: .group(group)) {
                    explicit[Attributes.Group.label.id] = label
                }
                if forLayout { explicit[Attributes.Group.fontname.id] = LabelWidths.groupLabelFontName }
                let attributes = translated(explicit, target: .group, graph: graph) {
                    try? graph.get(group: group, attribute: $0)
                }
                result += formatGroupAttributes(attributes)
                return result
            },
            onExitGroup: { (_: Group, _: VGraph, _: Int) throws(VError) -> String in
                "\t}\n"
            },
            onNode: { [self] (node: Node, graph: VGraph, _: Int) throws(VError) -> String in
                try formatNode(node, in: graph)
            },
            onEdge: { [self] (edge: Edge, graph: VGraph) throws(VError) -> String in
                try formatEdge(edge, in: graph, reversed: reversed.contains(edge.id))
            }
        )

        dotFile += try traverser.traverse(graph)

        // Emit {rank=same} blocks for nodes sharing an alignGroup value
        dotFile += emitAlignGroups(alignGroups)

        dotFile += "}\n"
        return dotFile
    }

    /// A few nodes of a [[Manual layout]] and the lines between two of them, and
    /// nothing else: no groups, no title.
    func excerpt(nodes: String, edges: [Edge], of graph: VGraph, reversed: Set<Edge.Id>) throws(VError) -> String {
        var dotFile = "digraph {\n" + formatGraphAttributes(graph: graph) + Self.keepingPositions + "\tsplines=true;\n" + nodes
        for edge in edges { dotFile += try formatEdge(edge, in: graph, reversed: reversed.contains(edge.id)) }
        return dotFile + "}\n"
    }

    /// `inputscale`: positions are in points. Removing overlap would move nodes whose position is given, too.
    private static let keepingPositions = "\tinputscale=72;\n\tesep=\"+\(VGraph.roomForLines)\";\n\toverlap=\"true\";\n"

    private func formatAttributes(graph: VGraph, node: Node) throws(VError) -> String {
        var attributes = translated(try graph.attributes(node: node), target: .node, graph: graph) {
            try? graph.get(node: node, attribute: $0)
        }
        // Graphviz is told each node's size (`fixedsize`), so the text cannot change
        // where the node goes. Graphviz would only warn ("size too small for label")
        // where it exceeds the box, as it does for a junctor whose label is its id.
        if attributes.contains(where: { $0.0 == Attributes.Node.fixedsize.id && $0.1 == "true" }) {
            attributes = attributes.map { $0.0 == Attributes.Node.wrappedText.id ? ($0.0, "") : $0 }
        }
        let styled = formatAttributeContainer(attributes, definitions: graph.attributeDefinitions)
        let base = [styled, try positionAttribute(of: node, in: graph)].filter { !$0.isEmpty }.joined(separator: ", ")
        // Derived so it cannot drift from the fill it describes. Safe to compute
        // here because Graphviz uses `color` for the pen, never for placement.
        guard let fill = graph.effectiveNodeLayout(for: node)?.distinguishingFill else { return base }
        let color = formatDotAttribute(name: "color", value: fill.hexString)
        return base.isEmpty ? color : base + ", " + color
    }

    /// Graphviz wants the centre, counted up, and a `!` to leave it there.
    private func positionAttribute(of node: Node, in graph: VGraph) throws(VError) -> String {
        guard graph.isLaidOutByHand, let centre = graph.boxAtPosition(of: node)?.center else { return "" }
        return formatDotAttribute(name: "pos", value: "\(centre.x),\(-centre.y)!")
    }

    private func formatGraphAttributes(graph: VGraph) -> String {
        var explicit = graph.graphAttributes()
        // Remove label — it is emitted separately with padding in export()
        explicit.removeValue(forKey: Attributes.Group.label.id)
        let attributes = translated(explicit, target: .group, graph: graph) { definition in
            definition.id == Attributes.Group.label.id ? nil : try? graph.get(graphAttribute: definition)
        }
        return formatAttributeContainer(attributes, definitions: graph.attributeDefinitions, isGraphLevel: true)
    }

    private func formatAttributes(graph: VGraph, edge: Edge, reversed: Bool) throws(VError) -> String {
        let explicit = try graph.attributes(edge: edge.id)
        var attributes = translated(explicit, target: .edge, graph: graph) {
            try? graph.get(edge: edge.id, attribute: $0)
        }
        if let lines = explicit[Attributes.Edge.wrappedText.id].flatMap({ try? [String].fromString($0) }) {
            let label = try paddedEdgeLabel(lines, in: graph)
            attributes = attributes.map { $0.0 == Attributes.Edge.label.id ? ($0.0, label) : $0 }
        }
        if reversed { attributes = turnedRound(attributes, of: edge, in: graph) }
        let base = formatAttributeContainer(attributes, definitions: graph.attributeDefinitions)
        // Graphviz would measure an end label in the edge's font, which is the label's.
        guard attributes.contains(where: { $0.0 == Attributes.Edge.headLabel.id || $0.0 == Attributes.Edge.tailLabel.id })
        else { return base }
        let font = Attributes.Edge.endLabelFont
        return [
            base, formatDotAttribute(name: "labelfontname", value: font.family.rawValue),
            formatDotAttribute(name: "labelfontsize", value: font.size.asString),
        ].joined(separator: ", ")
    }

    private func turnedRound(_ attributes: [(Attribute.Id, String)], of edge: Edge, in graph: VGraph) -> [(Attribute.Id, String)] {
        let otherEnd: [Attribute.Id: Attribute.Id] = [
            Attributes.Edge.arrowHead.id: Attributes.Edge.arrowTail.id,
            Attributes.Edge.arrowTail.id: Attributes.Edge.arrowHead.id,
            Attributes.Edge.headLabel.id: Attributes.Edge.tailLabel.id,
            Attributes.Edge.tailLabel.id: Attributes.Edge.headLabel.id,
        ]
        let dir = (try? graph.get(edge: edge.id, attribute: Attributes.Edge.dir)) ?? .forward
        return attributes.filter { $0.0 != Attributes.Edge.dir.id }.map { (otherEnd[$0.0] ?? $0.0, $0.1) }
            + [(Attributes.Edge.dir.id, dir.reversed.asString)]
    }

    /// Graphviz starts a label right at its line and lets the line bend into it.
    private func paddedEdgeLabel(_ lines: [String], in graph: VGraph) throws(VError) -> String {
        let direction: LayoutDirection = try graph.get(attribute: Attributes.Group.layoutDirection)
        switch direction {
        case .leftToRight, .rightToLeft, .bothSides:
            return "\n" + lines.joined(separator: "\n")
        case .topToBottom, .bottomToTop, .radial:
            return lines.map { "  " + $0 + "  " }.joined(separator: "\n")
        }
    }

    /// One DOT line per array element.
    private func formatArrayValue(_ value: String) -> String {
        guard let elements = try? [String].fromString(value) else { return value }
        return elements.joined(separator: "\n")
    }

    /// Converts point values to inches for width/height attributes
    private func convertPointsToInches(_ value: String) -> String {
        guard let numericValue = Double(value) else {
            return value
        }
        let inchValue = numericValue / 72.0
        return inchValue.asString
    }

    private func processAttributeValue(_ value: String, definition: AttributeDefinition) -> String {
        switch definition.typeAsString {
        case "[String]": formatArrayValue(value)
        case "LayoutDirection": (try? LayoutDirection.fromString(value))?.graphvizValue ?? value
        default: value
        }
    }

    private func formatDotAttribute(name: String, value: String) -> String {
        let needsConversion = name == "width" || name == "height"
        let finalValue = needsConversion ? convertPointsToInches(value) : graphvizSpelling(name: name, value: value)
        return "\(name)=\(DotText.quoted(finalValue))"
    }

    /// Values VGraph knows that Graphviz does not, spelled as the nearest thing it does.
    ///
    /// - Helvetica is nearer `DM Sans` than Times, which Graphviz would fall back to.
    /// - `person` is a C4 shape Graphviz cannot draw. It is laid out as a box.
    private func graphvizSpelling(name: String, value: String) -> String {
        switch (name, value) {
        case ("fontname", FontFamily.dmSans.rawValue), ("labelfontname", FontFamily.dmSans.rawValue):
            return forLayout ? value : FontFamily.helvetica.rawValue
        case ("shape", NodeShape.person.asString): return NodeShape.box.asString
        default: return value
        }
    }

    private func collectAlignGroups(graph: VGraph) throws(VError) -> [String: [Node]] {
        var groupedNodes: [String: [Node]] = [:]
        for node in graph.nodes {
            let alignGroup: String = try graph.get(node: node, attribute: Attributes.Node.alignGroup)
            guard !alignGroup.isEmpty else { continue }
            groupedNodes[alignGroup, default: []].append(node)
        }
        return groupedNodes
    }

    private func emitAlignGroups(_ groupedNodes: [String: [Node]]) -> String {
        var result = ""
        for (_, nodes) in groupedNodes.sorted(by: { $0.key < $1.key }) where nodes.count >= 2 {
            let nodeIds = nodes.map { DotText.quoted($0.id) }.joined(separator: "; ")
            result += "\t{ rank=same; \(nodeIds); }\n"
        }
        return result
    }

    /// Only includes attributes that have a Graphviz name in the translation table
    private func formatAttributeContainer(
        _ container: [(Attribute.Id, String)],
        definitions: AttributeDefContainer,
        isGraphLevel: Bool = false
    ) -> String {
        var dotAttributes: [String] = []

        for (attrId, value) in container {
            guard let graphvizName = Self.graphvizNames[attrId],
                let definition = definitions[attrId]
            else {
                continue
            }

            let processedValue = processAttributeValue(value, definition: definition)
            let attribute = formatDotAttribute(name: graphvizName, value: processedValue)
            dotAttributes.append(attribute)
        }

        // Graph-level attributes are formatted one per line with semicolons
        // Node/edge attributes are comma-separated on one line
        guard isGraphLevel else {
            return dotAttributes.joined(separator: ", ")
        }
        return dotAttributes.map { "\t\($0);\n" }.joined()
    }
}

extension LayoutDirection {
    /// Converts the descriptive name to Graphviz's `rankdir` value.
    public var graphvizValue: String {
        switch self {
        case .topToBottom: return "TB"
        case .leftToRight: return "LR"
        case .bottomToTop: return "BT"
        case .rightToLeft: return "RL"
        // Graphviz has neither: one is made by turning edges round, the other by another engine.
        case .bothSides, .radial: return "LR"
        }
    }
}
