import VGraph

/// Also the key the parser keeps a view's statement about a missing edge under.
func vglEnds(from: Node, to: Node) -> String { "\(from.id) -> \(to.id)" }

public struct VGLExporter: ForExportAGraph {
    public init() {}

    // MARK: - Comment emission

    /// `AttributeContainer` is a dictionary; without a deliberate order a
    /// document reorders itself between one save and the next.
    private func sortedForOutput(_ attributes: [Attribute.Id: String], in graph: VGraph) -> [(key: Attribute.Id, value: String)] {
        attributes.sorted { graph.attributeDefinitions[$0.key]!.vglKey < graph.attributeDefinitions[$1.key]!.vglKey }
    }

    private func leadingComment(_ attributes: AttributeContainer, _ id: Attribute.Id, indentation: String) -> String {
        guard let stored = attributes[id], !stored.isEmpty else { return "" }
        var output = ""
        for line in CommentAttributes.canonical(stored).split(separator: "\n", omittingEmptySubsequences: false) {
            output += line.isEmpty ? "\n" : "\(indentation)\(line)\n"
        }
        return output
    }

    /// What a layer holds that belongs in the text: not the comments or the
    /// declaration's own slots, which are written elsewhere, and never what the
    /// Display pipeline computes.
    private func authored(
        _ values: AttributeContainer, in graph: VGraph, except excluded: Set<Attribute.Id>
    ) -> AttributeContainer {
        values.filter { id, _ in
            !excluded.contains(id) && graph.attributeDefinitions[id].map { $0.category != .computed } ?? false
        }
    }

    private func trailingComment(_ attributes: AttributeContainer, _ id: Attribute.Id) -> String {
        guard let stored = attributes[id], !stored.isEmpty else { return "" }
        return "  \(CommentAttributes.canonical(stored))"
    }

    public func export(graph: VGraph) throws(VError) -> String {
        try graph.requirePristineForDocumentExport()
        var output = ""

        let graphId: String = try graph.get(graphAttribute: Attributes.Group.id)
        let graphLabel: String = try graph.get(graphAttribute: Attributes.Group.label)

        let notation = graph.notationName

        if !isBuiltinNotation(notation) {
            output += try reconstructVNotation(graph: graph, notationName: notation)
            output += "\n"
        }

        let typeDecl = ([notation] + graph.notationDefinition.extensions).joined(separator: ", ")

        let graphAttrs = graph.graphAttributes()

        // The file's own comments sit above the declaration, below any vnotation block.
        output += leadingComment(graphAttrs, Attributes.Group.comment.id, indentation: "")

        output += "vgraph \(graphId): \(typeDecl) \"\(StringEscaping.escape(graphLabel))\" {"
        output += trailingComment(graphAttrs, Attributes.Group.trailingComment.id)
        output += "\n"

        // The model's own values; the id and label are in the declaration.
        let authoredGraphAttrs = authored(
            try graph.attributes(in: .model, of: .root), in: graph,
            except: CommentAttributes.group.union([Attributes.Group.id.id, Attributes.Group.label.id]))

        for (key, value) in sortedForOutput(authoredGraphAttrs, in: graph) {
            output += "\t\(pair(graph.attributeDefinitions[key]!, value, indentation: "\t"))\n"
        }

        if !authoredGraphAttrs.isEmpty {
            output += "\n"
        }

        output += try body(of: graph, indent: 1)
        output += "}\n"
        for view in graph.views {
            output += "\n"
            output += try formatView(view, in: graph)
        }
        return output
    }

    /// A leading blank line is only a group's separator from what stands above it.
    func export(fragment graph: VGraph) throws(VError) -> String {
        try graph.requirePristineForDocumentExport()
        return String(try body(of: graph, indent: 0).drop(while: { $0 == "\n" }))
    }

    private func body(of graph: VGraph, indent: Int) throws(VError) -> String {
        let traverser = GraphStructureTraverser.forStringOutput(
            onEnterGroup: { [self] (group: Group, graph: VGraph, depth: Int) throws(VError) -> String in
                try formatGroupEnter(group, in: graph, indent: depth + indent)
            },
            onExitGroup: { (_: Group, _: VGraph, depth: Int) throws(VError) -> String in
                let indentation = String(repeating: "\t", count: depth + indent)
                return "\(indentation)}\n"
            },
            onNode: { [self] (node: Node, graph: VGraph, depth: Int) throws(VError) -> String in
                try formatNode(node, in: graph, indent: depth + indent)
            },
            onEdge: { [self] (edge: Edge, graph: VGraph) throws(VError) -> String in
                try formatEdge(edge, in: graph, indent: indent)
            },
            order: .nodesFirst
        )
        return try traverser.traverse(graph)
    }

    /// Walks the view's own keys, not the graph's elements, so a statement
    /// naming something the model lacks is written back like any other.
    private func formatView(_ view: ViewDeclaration, in graph: VGraph) throws(VError) -> String {
        var header = "vview \(view.name)"
        if let label = view.label { header += " \"\(StringEscaping.escape(label))\"" }
        let rootValues = authored(try graph.attributes(inView: view.name, of: .root), in: graph, except: [])
        if !rootValues.isEmpty { header += " \(bracketed(rootValues, in: graph, indentation: "\t"))" }

        var output = header + " {\n"
        for rule in view.rules { output += "\t\(format(rule))\n" }
        let keys = try graph.keys(inView: view.name)
        for key in keys where key.kind != .root && key.kind != .edge {
            var values = authored(try graph.attributes(inView: view.name, of: key), in: graph, except: [])
            var keyword: String
            switch key.kind {
            case .node: keyword = "node \(key.id)"
            case .nodeType: keyword = "node type: \(key.id)"
            case .group: keyword = "group \(key.id)"
            case .groupType: keyword = "group type: \(key.id)"
            case .root, .edge, .edgeType: continue
            }
            if values[Attributes.Group.isFolded.id] == "true", key.kind != .node {
                values[Attributes.Group.isFolded.id] = nil
                keyword = "folded " + keyword
            }
            output += "\t\(keyword)"
            if !values.isEmpty { output += " \(bracketed(values, in: graph, indentation: "\t"))" }
            output += "\n"
        }
        // Edge ids change when a file is opened, so they cannot decide the order.
        let valuesByEnds = try valuesByEnds(of: keys.filter { $0.kind == .edge }, inView: view, in: graph)
        for (ends, values) in valuesByEnds.sorted(by: { $0.key < $1.key }) where !values.isEmpty {
            output += "\tedge \(ends) \(bracketed(values, in: graph, indentation: "\t"))\n"
        }
        return output + "}\n"
    }

    private func valuesByEnds(
        of edges: [ItemKey], inView view: ViewDeclaration, in graph: VGraph
    ) throws(VError) -> [String: AttributeContainer] {
        var values: [String: AttributeContainer] = [:]
        for key in edges {
            let ends = graph.get(edge: Edge.Id(rawValue: key.id)).map { vglEnds(from: $0.from, to: $0.to) } ?? key.id
            let own = authored(try graph.attributes(inView: view.name, of: key), in: graph, except: [])
            values[ends, default: [:]].merge(own, uniquingKeysWith: { first, _ in first })
        }
        return values
    }

    private func format(_ rule: ViewRule) -> String {
        switch rule {
        case .expand(let distance): return "expand \(format(distance))"
        case .include(let selector): return "include \(format(selector))"
        case .exclude(let selector): return "exclude \(format(selector))"
        }
    }

    private func format(_ selector: Selector) -> String {
        var text: String
        switch selector.subject {
        case .everything: text = "*"
        case .nodes(let names): text = "node " + names.joined(separator: ", ")
        case .groups(let names): text = "group " + names.joined(separator: ", ")
        case .nodeTypes(let names): text = "node type: " + names.joined(separator: ", ")
        case .groupTypes(let names): text = "group type: " + names.joined(separator: ", ")
        }
        switch selector.reach {
        case .downstream(let distance)?: text += " downstream \(format(distance))"
        case .upstream(let distance)?: text += " upstream \(format(distance))"
        case .around(let distance)?: text += " +\(format(distance))"
        case nil: break
        }
        return text
    }

    private func format(_ distance: Distance) -> String {
        switch distance {
        case .steps(let steps): return "\(steps)"
        case .all: return "all"
        }
    }

    private func bracketed(_ values: AttributeContainer, in graph: VGraph, indentation: String) -> String {
        let pairs = sortedForOutput(values, in: graph).map { key, value -> String in
            pair(graph.attributeDefinitions[key]!, value, indentation: indentation)
        }
        return "[\(pairs.joined(separator: ", "))]"
    }

    private func formatNode(_ node: Node, in graph: VGraph, indent: Int) throws(VError) -> String {
        let indentation = String(repeating: "\t", count: indent)
        var output = ""

        let nodeType = try graph.nodeType(for: node)
        // Only get label if explicitly set on this node (not inherited default)
        let ownAttributes = graph.ownAttributes(node: node)
        let label = ownAttributes[Attributes.Node.label.id]

        output += leadingComment(ownAttributes, Attributes.Node.comment.id, indentation: indentation)

        // Only include label if it exists and is non-empty. An unlabeled node
        // defaults its label to its id in the parser, so it is emitted here
        // explicitly (e.g. `node leads: Relation "leads"`) — which is fine.
        if let label = label, !label.isEmpty {
            output += "\(indentation)node \(node.id): \(nodeType.id) \"\(StringEscaping.escape(label))\""
        } else {
            output += "\(indentation)node \(node.id): \(nodeType.id)"
        }

        let nonDefaultAttrs = authored(
            ownAttributes, in: graph, except: CommentAttributes.node.union([Attributes.Node.label.id]))

        if !nonDefaultAttrs.isEmpty {
            output += " \(bracketed(nonDefaultAttrs, in: graph, indentation: indentation))"
        }

        output += trailingComment(ownAttributes, Attributes.Node.trailingComment.id)
        output += "\n"
        return output
    }

    private func formatGroupEnter(_ group: Group, in graph: VGraph, indent: Int) throws(VError) -> String {
        let indentation = String(repeating: "\t", count: indent)
        var output = ""

        let groupId = group.id.description
        let label = graph.label(of: .group(group)) ?? ""
        let slots: (leading: Attribute.Id, trailing: Attribute.Id, label: Attribute.Id) =
            graph.isDetailed(group)
            ? (Attributes.Node.comment.id, Attributes.Node.trailingComment.id, Attributes.Node.label.id)
            : (Attributes.Group.comment.id, Attributes.Group.trailingComment.id, Attributes.Group.label.id)
        // The group's own values, not its type's: a type that starts folded is not
        // a `folded` group, and a `false` against it is written as `isFolded`.
        let attributes = graph.attributes(group: group)
        let isFolded = attributes[Attributes.Group.isFolded.id] == "true"

        let groupType = graph.nodeType(of: group)?.description ?? graph.groupType(of: group)?.description ?? ""
        let typeSlot = groupType.isEmpty ? "" : ": \(groupType)"

        // The separating blank line comes first: the comments stay welded to the
        // declaration, so re-parsing finds the blank outside the run.
        output += "\n"
        output += leadingComment(attributes, slots.leading, indentation: indentation)

        let keyword = isFolded ? "folded group" : "group"
        output += "\(indentation)\(keyword) \(groupId)\(typeSlot) \"\(StringEscaping.escape(label))\" {"
        output += trailingComment(attributes, slots.trailing)
        output += "\n"

        var excluded: Set<Attribute.Id> = [slots.leading, slots.trailing, slots.label, Attributes.Group.id.id]
        if isFolded { excluded.insert(Attributes.Group.isFolded.id) }
        let nonDefaultAttrs = authored(attributes, in: graph, except: excluded)

        for (key, value) in sortedForOutput(nonDefaultAttrs, in: graph) {
            output += "\(indentation)\t\(pair(graph.attributeDefinitions[key]!, value, indentation: "\(indentation)\t"))\n"
        }

        return output
    }

    private func formatEdge(_ edge: Edge, in graph: VGraph, indent: Int) throws(VError) -> String {
        let indentation = String(repeating: "\t", count: indent)
        var output = ""

        let edgeType = try graph.edgeType(for: edge.id)
        let ownAttributes = graph.ownAttributes(edge: edge.id)

        output += leadingComment(ownAttributes, Attributes.Edge.comment.id, indentation: indentation)
        output += "\(indentation)edge \(vglEnds(from: edge.from, to: edge.to))"

        let inferred = graph.inferredEdgeType(from: try graph.nodeType(for: edge.from), to: try graph.nodeType(for: edge.to))
        if inferred?.id != edgeType.id {
            output += ": \(edgeType.id)"
        }

        let attributes = try graph.attributes(edge: edge.id)
        if let labelValue = attributes[Attributes.Edge.label.id] {
            output += " \"\(StringEscaping.escape(labelValue))\""
        }

        let nonDefaultAttrs = authored(
            ownAttributes, in: graph, except: CommentAttributes.edge.union([Attributes.Edge.label.id]))
        if !nonDefaultAttrs.isEmpty {
            output += " \(bracketed(nonDefaultAttrs, in: graph, indentation: indentation))"
        }

        output += trailingComment(ownAttributes, Attributes.Edge.trailingComment.id)
        output += "\n"
        return output
    }

    // MARK: - VNotation reconstruction

    private func isBuiltinNotation(_ name: String) -> Bool {
        NotationRegistry.entries.contains { $0.id == name }
    }

    /// What the notation a `vnotation` extends, and the document's extensions, say:
    /// read from the same graph's built-in layer rather than from a rebuilt copy.
    private struct Base {
        let entry: NotationEntry?
        let extensionNodeTypes: Set<NodeType>
        let extensionEdgeTypes: Set<EdgeType.Id>
        let graph: VGraph

        init?(of graph: VGraph) {
            let definition = graph.notationDefinition
            let extensions = definition.extensions.compactMap { NotationRegistry.extensionEntry(for: $0) }
            entry = definition.extends.flatMap { NotationRegistry.entry(for: $0) }
            guard entry != nil || !extensions.isEmpty else { return nil }
            extensionNodeTypes = Set(extensions.flatMap { $0.nodeContent.nodeTypes })
            extensionEdgeTypes = Set(extensions.flatMap { $0.edgeContent(graph.nodeTypes).edgeTypes.map { $0.id } })
            self.graph = graph
        }

        func has(nodeType: NodeType) -> Bool {
            extensionNodeTypes.contains(nodeType) || entry?.nodeTypeDefinitions.contains { $0.nodeType == nodeType } == true
        }
        func has(edgeType: EdgeType.Id) -> Bool { extensionEdgeTypes.contains(edgeType) || entry?.has(edgeType: edgeType) == true }
        func has(groupType: GroupType) -> Bool { entry?.groupTypeDefinitions.contains { $0.groupType == groupType } == true }

        func value<T: AttributeType>(_ definition: TypedAttributeDefinition<T>, of key: ItemKey) -> T? {
            graph.value(definition, of: key, through: .builtin)
        }
    }

    private func reconstructVNotation(graph: VGraph, notationName: String) throws(VError) -> String {
        let extendsName = graph.notationDefinition.extends ?? ""
        let base = Base(of: graph)

        var output = "vnotation \(notationName)"
        if !extendsName.isEmpty {
            output += " extends \(extendsName)"
        }
        output += " {\n"

        // Graph-level attributes: emit those that differ from base (or from default if no base)
        // The comments belong to the document, which emits them itself as `//`
        // lines; a graph attribute is only where they are stored.
        let vnotationExcludedAttrs: Set<Attribute.Id> = CommentAttributes.group.union([
            Attributes.Group.id.id,
            Attributes.Group.label.id,
        ])
        let ownGraphAttrs = authored(
            try graph.attributes(in: .vnotation, of: .root), in: graph, except: vnotationExcludedAttrs)
        let graphLines = ownGraphAttrs.map { attrId, value in
            let def = graph.attributeDefinitions[attrId]!
            return (key: def.camelCaseKey, value: quoteIfNeeded(vnotationValue(value, for: def)))
        }
        for line in graphLines.sorted(by: { $0.key.lowercased() < $1.key.lowercased() }) {
            output += "\t\(line.key): \(line.value)\n"
        }

        // Every declaration, not only the ones a node type names: dropping an
        // unused one would delete something the author wrote. Sorted because the
        // graph carries a table, which has no source order to preserve.
        let declaredIcons = graph.declaredIcons
        if !declaredIcons.isEmpty {
            output += "\n"
            for name in declaredIcons.keys.sorted() {
                let artwork = declaredIcons[name]!
                let box = [artwork.minX, artwork.minY, artwork.width, artwork.height].map { $0.vglSpelling }
                output += "\ticon \(name) [viewBox: \"\(box.joined(separator: " "))\", path: \"\(artwork.path)\"]\n"
            }
        }

        output += section(
            try graph.nodeTypes.map { (type) throws(VError) in try reconstructNodeTypeSpec(nodeType: type, graph: graph, base: base) })
        output += section(graph.edgeTypes.map { reconstructEdgeTypeSpec(edgeType: $0, graph: graph, base: base) })

        let groupTypeLines = graph.groupTypes.map { type -> String? in
            guard !type.isUnknown else { return nil }
            let keys = ownFrameKeys(at: ItemKey(type), in: graph)
            guard !(base?.has(groupType: type) ?? false) || !keys.isEmpty else { return nil }
            let attrsStr = keys.isEmpty ? "" : " [" + keys.map { "\($0.key): \($0.value)" }.joined(separator: ", ") + "]"
            return "group type: \(type.description)\(attrsStr)"
        }
        output += section(groupTypeLines)

        let declaredChecks = graph.notationDefinition.declaredQualityChecks
        if !declaredChecks.isEmpty {
            output += "\n"
            for spec in declaredChecks {
                output += "\tqualityCheck: \(spec.specString)\n"
            }
        }

        let names = graph.notationDefinition.declaredTransforms
        if !names.isEmpty {
            if declaredChecks.isEmpty { output += "\n" }
            for name in names {
                output += "\ttransform: \(name)\n"
            }
        }

        output += "}\n"
        return output
    }

    private func section(_ lines: [String?]) -> String {
        let written = lines.compactMap { $0 }
        return written.isEmpty ? "" : "\n" + written.map { "\t\($0)\n" }.joined()
    }

    private func ownFrameKeys(at key: ItemKey, in graph: VGraph) -> [(key: String, value: String)] {
        graph.declaredFrame(of: key).map { (key: $0.key, value: quoteIfNeeded($0.value)) }
    }

    private func reconstructNodeTypeSpec(nodeType: NodeType, graph: VGraph, base: Base?) throws(VError) -> String? {
        let isInBase = base?.has(nodeType: nodeType) ?? false
        let key = ItemKey(nodeType)

        // For types not in the base, emit a full declaration.
        // For types in the base, emit only changed attributes (override mode).
        var attrs: [(key: String, value: String)] = []

        let nodeStyle: NodeStyle = try graph.get(nodeType: nodeType, attribute: Attributes.Node.nodeStyle)
        let bgColor: VColor = try graph.get(nodeType: nodeType, attribute: Attributes.Node.backgroundColor)
        let iconInfo: IconInfo? = try? graph.get(nodeType: nodeType, attribute: Attributes.Node.iconInfo)
        let category: String = (try? graph.get(nodeType: nodeType, attribute: Attributes.Node.category)) ?? ""
        let fontsize: Double = (try? graph.get(nodeType: nodeType, attribute: Attributes.Node.fontsize)) ?? Attributes.Node.fontsize.defaultValue

        if isInBase {
            let base = base!
            let baseNodeStyle = base.value(Attributes.Node.nodeStyle, of: key) ?? Attributes.Node.nodeStyle.defaultValue
            let baseBgColor = base.value(Attributes.Node.backgroundColor, of: key) ?? Attributes.Node.backgroundColor.defaultValue
            let baseIconInfo: IconInfo? = base.value(Attributes.Node.iconInfo, of: key)
            let baseCategory = base.value(Attributes.Node.category, of: key) ?? ""
            let baseFontsize = base.value(Attributes.Node.fontsize, of: key) ?? Attributes.Node.fontsize.defaultValue

            if nodeStyle != baseNodeStyle { attrs.append(("nodeStyle", nodeStyle.asString)) }
            if bgColor != baseBgColor { attrs.append(("backgroundColor", "\"\(bgColor.hexString)\"")) }
            if let iconInfo, let baseIconInfo {
                if iconInfo.iconName != baseIconInfo.iconName { attrs.append(("icon", "\"\(iconInfo.iconName)\"")) }
                if iconInfo.iconColor != baseIconInfo.iconColor { attrs.append(("iconColor", "\"\(iconInfo.iconColor.hexString)\"")) }
                if iconInfo.iconSize != baseIconInfo.iconSize { attrs.append(("iconSize", "\(Int(iconInfo.iconSize))")) }
            } else if let iconInfo, baseIconInfo == nil {
                attrs.append(("icon", "\"\(iconInfo.iconName)\""))
            }
            if category != baseCategory && !category.isEmpty { attrs.append(("category", "\"\(category)\"")) }
            if fontsize != baseFontsize { attrs.append(("fontsize", "\(Int(fontsize))")) }

            // Deliberately no early return here — see the isEmpty check below the
            // bound append.
        } else {
            attrs.append(("nodeStyle", nodeStyle.asString))
            attrs.append(("backgroundColor", "\"\(bgColor.hexString)\""))
            if let iconInfo, nodeStyle.needsIcon && !iconInfo.iconName.isEmpty {
                attrs.append(("icon", "\"\(iconInfo.iconName)\""))
                if iconInfo.iconColor.hexString != VNotationTypeAttributes.defaultIconColorHex(for: nodeStyle) {
                    attrs.append(("iconColor", "\"\(iconInfo.iconColor.hexString)\""))
                }
            }
            if nodeStyle.needsCategory && !category.isEmpty {
                attrs.append(("category", "\"\(category)\""))
            }
            if fontsize != Attributes.Node.fontsize.defaultValue {
                attrs.append(("fontsize", "\(Int(fontsize))"))
            }
        }

        let adds = (try? graph.get(nodeType: nodeType, attribute: Attributes.Node.addsToNeighborhood)) ?? .none
        let baseAdds = (isInBase ? base?.value(Attributes.Node.addsToNeighborhood, of: key) : nil) ?? .none
        if adds != baseAdds { attrs.append(("addsToNeighborhood", adds.asString)) }

        attrs.append(
            contentsOf: boundAttrs(
                Bound.nodeBounds,
                read: { definition in try? graph.get(nodeType: nodeType, attribute: definition) },
                base: base.map { base in { definition in base.value(definition, of: key) } }))

        let ownDetailTypes = graph.detailTypes(of: nodeType, declaredIn: .vnotation)
        if !ownDetailTypes.isEmpty {
            attrs.append(("detailedBy", "(\(ownDetailTypes.map { $0.id }.joined(separator: ", ")))"))
        }
        attrs.append(contentsOf: ownFrameKeys(at: key, in: graph))

        // Must stay below the appends: a bound can be the only difference from the
        // base, and deciding "nothing changed" first would drop the declaration.
        if isInBase && attrs.isEmpty { return nil }

        let attrsStr = attrs.map { "\($0.key): \($0.value)" }.joined(separator: ", ")
        return "node type: \(nodeType.id) [\(attrsStr)]"
    }

    /// Emit every bound that differs from the base notation (or from its default
    /// when there is no base). Driven by `Bound`'s own table so the exporter
    /// and `DynamicNotation`, which reads them, cannot disagree about the spellings.
    private func boundAttrs(
        _ bounds: [Bound.Name],
        read: (TypedAttributeDefinition<Int>) -> Int?,
        base: ((TypedAttributeDefinition<Int>) -> Int?)?
    ) -> [(key: String, value: String)] {
        var result: [(key: String, value: String)] = []
        for bound in bounds {
            let value = read(bound.definition) ?? Bound.unbounded
            let reference = base.flatMap { $0(bound.definition) } ?? Bound.unbounded
            guard value != reference else { continue }
            result.append((bound.name, "\(value)"))
        }
        return result
    }

    private func reconstructEdgeTypeSpec(edgeType: EdgeType, graph: VGraph, base: Base?) -> String? {
        let isInBase = base?.has(edgeType: edgeType.id) ?? false
        let key = ItemKey(edgeType.id)
        let written = (try? graph.attributes(in: .vnotation, of: key)) ?? [:]
        var attrs: [(key: String, value: String)] = []

        func append<T: AttributeType>(
            _ key: String, _ definition: TypedAttributeDefinition<T>, spelled: (T) -> String = { $0.asString }
        ) {
            if let badlyTyped = written[definition.id], !definition.asDefinition.accepts(badlyTyped) {
                attrs.append((key, badlyTyped))
                return
            }
            let value = (try? graph.get(edgeType: edgeType.id, attribute: definition)) ?? definition.defaultValue
            let reference = (isInBase ? base?.value(definition, of: ItemKey(edgeType.id)) : nil) ?? definition.defaultValue
            if value != reference { attrs.append((key, spelled(value))) }
        }
        append("arrowHead", Attributes.Edge.arrowHead)
        append("arrowTail", Attributes.Edge.arrowTail)
        append("style", Attributes.Edge.style)
        append("color", Attributes.Edge.color) { $0.hexString }
        // `asString` rounds.
        append("penwidth", Attributes.Edge.penwidth) { "\($0)" }
        append("constraint", Attributes.Edge.constraint)
        append("dir", Attributes.Edge.dir)
        append("headLabel", Attributes.Edge.headLabel)
        append("tailLabel", Attributes.Edge.tailLabel)
        append("len", Attributes.Edge.len)
        append("labelangle", Attributes.Edge.labelangle)
        append("labeldistance", Attributes.Edge.labeldistance)

        attrs.append(
            contentsOf: boundAttrs(
                Bound.edgeBounds,
                read: { definition in try? graph.get(edgeType: edgeType.id, attribute: definition) },
                base: base.map { base in { definition in base.value(definition, of: key) } }))

        if isInBase && attrs.isEmpty { return nil }

        var line = "edge type: \(edgeType.id)  from: \(edgeType.from.id)  to: \(edgeType.to.id)"
        if !attrs.isEmpty {
            // Values in `attrs` are raw: quoting is decided here and only here.
            let attrStr = attrs.map { "\($0.key): \(quoteIfNeeded($0.value))" }.joined(separator: ", ")
            line += " [\(attrStr)]"
        }
        return line
    }

    private func quoteIfNeeded(_ value: String) -> String {
        needsQuoting(value) ? "\"\(StringEscaping.escape(value))\"" : value
    }

    private func pair(_ def: AttributeDefinition, _ storedValue: String, indentation: String) -> String {
        if def.holdsAList, let list = VGLList(storedValue) {
            return "\(def.camelCaseKey): \(list.laidOut(indentation: indentation))"
        }
        return "\(def.camelCaseKey): \(quoteIfNeeded(written(storedValue, for: def)))"
    }

    /// A direction has several spellings (`LR`, `"Left to Right"`); one that is
    /// none of them stays as the author wrote it.
    private func written(_ storedValue: String, for def: AttributeDefinition) -> String {
        guard def.id == Attributes.Group.layoutDirection.id,
            let direction = try? LayoutDirection.fromString(storedValue)
        else { return storedValue }
        return direction.value
    }

    /// Enum types use the `.value` property (Swift case name) instead of the readableName.
    private func vnotationValue(_ storedValue: String, for def: AttributeDefinition) -> String {
        if def.id == Attributes.Group.diagramLogic.id,
            let parsed = try? DiagramLogic.fromString(storedValue)
        {
            return parsed.value
        }
        return written(storedValue, for: def)
    }

    /// Whether a value has to be written quoted. `Parser.value()` takes a quoted
    /// label, one bare `.identifier` or one bare `.number` — so asking the lexer
    /// keeps the two in step, where a blacklist of bad characters could only ever
    /// be as complete as the last bug found against it (`VGLExporterQuotingTest`).
    private func needsQuoting(_ value: String) -> Bool {
        let tokens = Lexer(source: value).scanTokens()
        guard tokens.count == 2 else { return true }  // one token plus .eof
        let token = tokens[0]
        guard token.type == .identifier || token.type == .number else { return true }
        // A trailing `//` comment is dropped rather than tokenised, so `a//b`
        // also reaches here as a single token; the span check catches it.
        return token.start != 0 || token.end != value.count
    }

}
