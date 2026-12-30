import VGraph

/// The application layer: the use cases, expressed against ports only.
/// Assembling the app means choosing a `Ports` conformer — see `AppPorts`.
public struct VGraphApplication<Ports: AppPorts> {
    /// What this wiring's renderer draws — so a driver can name a render's
    /// result without importing the adapter that decides it.
    public typealias Drawing = Ports.Renderer.Drawing

    /// Internal, not private: `GraphSession` drives the same ports.
    let ports: Ports

    /// App decides *where* in the pipeline layout runs, never how it is computed.
    let displayPipeline: GraphTransform
    /// As far as every node of a [[Manual layout]] has its position.
    let positioning: GraphTransform

    public init(ports: Ports) {
        self.ports = ports
        let engine = ports.layoutEngine
        let layout: GraphTransform = { graph throws(VError) in try engine.layout(graph: graph) }
        self.displayPipeline = DisplayPipeline.full(layout: layout, images: ports.images)
        self.positioning = TransformStep.pipeline(DisplayPipeline.stepsToPositions(layout: layout, images: ports.images))
    }

    public func parseGraph(_ input: String) throws(VError) -> VGraph {
        try ports.parser.parse(source: input)
    }

    /// A built-in notation's self-describing Markdown, or `nil` for a name the
    /// registry does not know. `title` replaces the notation's name as the H1.
    public func describeNotation(_ notation: String, title: String? = nil) -> String? {
        guard let entry = NotationRegistry.entry(for: notation) else { return nil }
        let example = exampleGraphs.first { (try? parseGraph($0.vgl))?.notationName == entry.id.id }
        return NotationMarkdown.render(entry: entry, displayTitle: title ?? notation, exampleVGL: example?.vgl)
    }

    /// The Markdown for the notation `source` is written in, a `vnotation` included:
    /// one has no name outside the document that declares it.
    public func describeNotation(in source: String, title: String? = nil) throws(VError) -> String {
        NotationMarkdown.render(notationOf: try parseGraph(source), displayTitle: title)
    }

    /// What every notation checks, as Markdown: the list a notation's own leaves out.
    public func describeCommonChecks() -> String {
        NotationMarkdown.renderCommonChecks()
    }

    /// The rules `describeNotation` lists, each with its counterexample, for a page
    /// that links them; `nil` for a name the registry does not know.
    public func describeRules(_ notation: String) -> [StatedRule]? {
        NotationRegistry.entry(for: notation).map { Notations.statedRules(of: $0) }
    }

    public func describeRules(in source: String) throws(VError) -> [StatedRule] {
        Notations.statedRules(in: try parseGraph(source))
    }

    public func describeCommonRules() -> [StatedRule] {
        GenericQualityChecks.all.map { StatedRule(rule: $0.rule, check: $0.name, counterexample: nil) }
    }

    /// `name` is one of `Report.Kind`, and `reach` is written as in a view.
    public func report(
        _ name: String, of input: String, nodeTypes: [String] = [], reach: String? = nil, pictureName: ((Int) -> String)? = nil
    ) throws(VError) -> WrittenReport {
        let kind = try Report.Kind(named: name)
        let reach = try reach.map { (text) throws(VError) in try ports.parser.reach(text) }
        let report = try parseGraph(input).report(
            kind, Report.Parameters(nodeTypes: nodeTypes, reach: reach), figures: pictureName != nil)
        return try write(report, pictureName: pictureName)
    }

    /// Render targets only — `VGLExporter` refuses the transformed graph this produces.
    public func exportGraph(_ input: String, using exporter: some ForExportAGraph) throws(VError)
        -> String
    {
        let graph = try parseGraph(input)
        let transformedGraph = try TransformStep.pipeline(Notations.extensionSteps)(graph)
        return try exporter.export(graph: transformedGraph)
    }

    /// Re-export VGL in canonical form (`vgraph vgl`).
    public func exportToVGL(_ input: String) throws(VError) -> String {
        try exportDocument(graph: parseGraph(input))
    }

    /// Serialise a graph back to document text, transform-free — deliberately not
    /// `exportGraph`, whose output the document exporter now refuses outright.
    public func exportDocument(graph: VGraph) throws(VError) -> String {
        try ports.documentExporter.export(graph: graph)
    }

    public func layoutGraph(_ input: String) throws(VError) -> VGraph {
        try displayPipeline(try parseGraph(input))
    }

    /// The checks run on the parsed graph, before any view or layout; view
    /// findings on the view, drawing findings on what was drawn. Without a
    /// `view` the model is shown, even in a document that declares views.
    public func renderGraph(_ input: String, view: String? = nil, darkMode: Bool = false) throws(VError)
        -> RenderResult<Drawing>
    {
        let graph = try parseGraph(input)
        return try renderGraph(graph: graph, sourceVGL: input, view: view, darkMode: darkMode)
    }

    /// Without a `view`, the document's default view. `renderGraph` draws the full
    /// model then, which the MCP servers rely on.
    public func renderAsOpened(_ input: String, view: String? = nil, darkMode: Bool = false) throws(VError)
        -> RenderResult<Drawing>
    {
        let graph = try parseGraph(input)
        return try renderGraph(graph: graph, sourceVGL: input, view: view ?? graph.defaultView, darkMode: darkMode)
    }

    /// Never a failure: a picture that is only a picture is a normal thing to
    /// be handed, unlike being asked to draw with no renderer.
    public func recognize(_ text: String) -> Recognition {
        ports.renderer.recognize(text)
    }

    /// Render an already-parsed graph — the OriginGraph a [[GraphSession]] holds
    /// after a VCommand mutated it — with no round-trip through text.
    public func renderGraph(
        graph: VGraph, sourceVGL: String, view: String? = nil, darkMode: Bool = false, interactive: Bool = false
    ) throws(VError) -> RenderResult<Drawing> {
        let layoutedGraph = try displayPipeline(try graph.displaying(view: view))
        let drawing = try ports.renderer.draw(
            graph: layoutedGraph, darkMode: darkMode, interactive: interactive)
        let qualityReport = QualityReport(
            model: Notations.analyzeQuality(graph: graph).model,
            view: view.map { ViewFindings.unknownNames(in: graph, view: $0) } ?? [],
            drawing: DrawingFindings.all(in: layoutedGraph))
        let renderer = ports.renderer
        return RenderResult(
            rendered: renderer.serialize(drawing, sourceVGL: sourceVGL), drawing: drawing,
            qualityReport: qualityReport)
    }

    public func write(_ report: Report, pictureName: ((Int) -> String)? = nil) throws(VError) -> WrittenReport {
        var pictures: [WrittenReport.Picture] = []
        if let pictureName {
            for figure in report.figures {
                // Each figure has a caption; the diagram's title would repeat under every one.
                let untitled = try figure.graph.setting(graphAttribute: Attributes.Group.label(""))
                // Not `renderGraph`: showing no view would drop the settings of the one the figure came from.
                let drawing = try ports.renderer.draw(graph: try displayPipeline(untitled), darkMode: false, interactive: false)
                pictures.append(
                    WrittenReport.Picture(
                        name: pictureName(pictures.count + 1), rendered: ports.renderer.serialize(drawing, sourceVGL: nil)))
            }
        }
        return WrittenReport(text: ports.reportWriter.write(report, pictures: pictures.map { $0.name }), pictures: pictures)
    }

    public func analyzeQuality(_ input: String) throws(VError) -> QualityReport {
        Notations.analyzeQuality(graph: try parseGraph(input))
    }

    /// Syntax-highlight HTML for the editor overlay (spans reconstructing `input`
    /// verbatim). `semantic` uses the parse-backed pass; `diagnostics`, if given,
    /// overlays the report's locatable errors/warnings as tooltip markers.
    public func highlightHTML(_ input: String, semantic: Bool, diagnostics: QualityReport? = nil)
        -> String
    {
        semantic
            ? ports.highlighter.semanticHighlightHTML(source: input, report: diagnostics)
            : ports.highlighter.lexicalHighlightHTML(source: input)
    }

    public func debugReport(_ input: String) throws(VError) -> String {
        let graph = try parseGraph(input)
        let typedGraph = graph.typedGraph
        return graph.debugDescription + "\n\nTypedGraph stats:"
            + "\n  Nodes: \(typedGraph.nodes.count)"
            + "\n  Edges: \(typedGraph.edges.count)"
            + "\n  Node types: \(typedGraph.nodeTypes.count)"
            + "\n  Edge types: \(typedGraph.edgeTypes.count)"
    }

    /// `[{"name": "…", "label": "…"}]` in document order; `label` is omitted when the
    /// view has none.
    public func listViewsJSON(_ input: String) throws(VError) -> String {
        let entries = try parseGraph(input).views.map { view in
            let label = view.label.map { ",\"label\":\"\(escapeJSON($0))\"" } ?? ""
            return "{\"name\":\"\(escapeJSON(view.name))\"\(label)}"
        }
        return "[\(entries.joined(separator: ","))]"
    }

    public func decomposeWrappedInJSON(_ input: String, node: String) throws(VError) -> String {
        let session = try makeSession(vgl: input)
        try session.decompose(node)
        return "{\"vgl\":\"\(escapeJSON(try session.exportVGL()))\"}"
    }

    /// The JSON `body` makes, or `{"error": "…"}`.
    public func jsonOrError(_ body: (Self) throws(VError) -> String) -> String {
        do {
            return try body(self)
        } catch {
            return "{\"error\":\"\(escapeJSON("\(error)"))\"}"
        }
    }

    /// Internal, not private: `renderGraphWrappedInJSON` in `Composition/` builds JSON too.
    func escapeJSON(_ string: String) -> String {
        // Scalars, not characters: "\r\n" is one Character, which a search for either half misses.
        string.unicodeScalars.reduce(into: "") { json, scalar in
            switch scalar {
            case "\\": json += "\\\\"
            case "\"": json += "\\\""
            case "\n": json += "\\n"
            case "\r": json += "\\r"
            case "\t": json += "\\t"
            case "\0"..<"\u{10}": json += "\\u000" + String(scalar.value, radix: 16)
            case "\u{10}"..<" ": json += "\\u00" + String(scalar.value, radix: 16)
            default: json.unicodeScalars.append(scalar)
            }
        }
    }

    /// Build a live [[GraphSession]] over `vgl`, wired to this app's ports.
    /// `versionStore` decides where that session's history lives; `observer` is
    /// told after each settled change (ADR-0013).
    public func makeSession<
        VersionStore: ForStoreDocumentVersions, Observer: ForObserveDocumentChanges
    >(
        vgl: String, versionStore: VersionStore, observer: Observer
    ) throws(VError) -> GraphSession<Ports, VersionStore, Observer> {
        try GraphSession(app: self, vgl: vgl, versionStore: versionStore, observer: observer)
    }

    /// `makeSession(vgl:versionStore:observer:)` for a session nothing watches —
    /// a driver that moves its own views, or none at all.
    public func makeSession<VersionStore: ForStoreDocumentVersions>(
        vgl: String, versionStore: VersionStore
    ) throws(VError) -> GraphSession<Ports, VersionStore, NullDocumentObserver> {
        try makeSession(vgl: vgl, versionStore: versionStore, observer: NullDocumentObserver())
    }

    /// `makeSession(vgl:versionStore:)` with the default in-memory history.
    public func makeSession(vgl: String) throws(VError)
        -> GraphSession<Ports, InMemoryVersionStore, NullDocumentObserver>
    {
        try makeSession(vgl: vgl, versionStore: InMemoryVersionStore())
    }
}
