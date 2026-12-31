// Uses BridgeJS @JS macros for automatic Swift <-> JavaScript type marshalling.
// BridgeJS generates TypeScript declarations and handles all memory management.

import App
import JavaScriptKit
import VGraph
import VGraphEditor
import VGraphSVG

// MARK: - JavaScriptKit runtime re-export

// Re-export JavaScriptKit's closure feature-detection function under its
// canonical wasm export name.
//
// JavaScriptKit's SwiftRuntime (Package/runtime.js `get closureDeallocator`,
// reached from `swjs_create_function`) calls
// `instance.exports.swjs_library_features()` the first time any `JSClosure`
// is created — which for this module happens when the editor wires its
// textarea event listeners. JavaScriptKit exposes that function with
// `@_expose(wasm, "swjs_library_features")`, but that attribute only
// reliably produces a wasm export from the *root executable target*; from a
// dependency library (JavaScriptKit) the export is dropped, so without this
// shim the editor mount throws "swjs_library_features is not a function".
// The engine's string-only @JS functions never create a closure, so this
// gap only surfaced once the editor was added.
//
// Defining our own `@_expose` here (same mechanism that makes the bjs_*
// exports work) emits the export. We can't forward to JavaScriptKit's
// `_swjs_library_features` — that dependency-module symbol is stripped and
// fails to link cross-module — so we mirror its trivial body instead:
// JavaScriptKit's Features.swift returns the `weakRefs` feature bit
// (1 << 0) unless built with JAVASCRIPTKIT_WITHOUT_WEAKREFS (which we don't).
// All target browsers support WeakRef/FinalizationRegistry.
@_expose(wasm, "swjs_library_features")
public func _vgraph_swjs_library_features() -> Int32 {
    1  // LibraryFeatures.weakRefs
}

// Re-export JavaScriptKit's BridgeJS closure-release function under its
// canonical wasm export name — same dependency-`@_expose`-gets-stripped
// problem as `swjs_library_features` above.
//
// The JS-side closure registry (bridge-js.js `swiftClosureRegistry`, from
// ElementaryUI's BrowserRuntime) calls
// `instance.exports.bjs_release_swift_closure(pointer)` to free a Swift
// closure once JS is done with it. That function is
// `@_expose(wasm, "bjs_release_swift_closure")` in the JavaScriptKit
// dependency (BridgeJSIntrinsics.swift), but the dependency-library export
// is dropped by the linker, so releasing ANY Swift event closure (every
// ElementaryUI `.onInput`/`.onClick`/`.onMouseMove`/… handler, most visibly
// the splitter's transient drag overlay) threw
// "bjs_release_swift_closure is not a function" and leaked the closure box.
//
// Its body is a trivial one-liner (release the boxed closure), so — as with
// the shim above, and to avoid a duplicate-export clash with the stripped
// dependency symbol — we mirror it from the root target rather than forward.
@_expose(wasm, "bjs_release_swift_closure")
public func _vgraph_bjs_release_swift_closure(_ pointer: UnsafeMutableRawPointer) {
    Unmanaged<AnyObject>.fromOpaque(pointer).release()
}

// MARK: - Editor entry points

/// Mount the ElementaryUI-based interactive editor into the DOM element with
/// the given id. Builds a textarea + Render button + status line (managed by
/// ElementaryUI) plus a live SVG preview, and renders the default VGL.
@JS public func mountEditor(elementId: String) {
    VGraphEditor.mountEditor(elementId: elementId)
}

@JS public func editorRenderNow() {
    VGraphEditor.editorRenderNow()
}

@JS public func editorLongPressFired() {
    VGraphEditor.editorLongPressFired()
}

@JS public func editorClipboardRead(text: String) {
    VGraphEditor.editorClipboardRead(text: text)
}

/// The bytes of an image, as a `Uint8Array`, for a name the editor asked
/// `__vgraphImages` about. Answers the name to keep them under, which is empty when
/// they are no image the editor can show.
@JS public func editorImageArrived(name: String, bytes: JSObject) -> String {
    VGraphEditor.editorImageArrived(name: name, bytes: bytes)
}

/// The same for one the host remembered, without drawing it.
@JS public func editorImageRecalled(name: String, bytes: JSObject) {
    VGraphEditor.editorImageRecalled(name: name, bytes: bytes)
}

@JS public func editorImagesRecalled() {
    VGraphEditor.editorImagesRecalled()
}

/// There is no image at a web address, or not any more. `node` is as `load` was given it.
@JS public func editorImageNotFound(url: String, node: String) {
    VGraphEditor.editorImageNotFound(url: url, node: node)
}

/// There is one, but the website does not let other pages have it.
@JS public func editorImageRefused(url: String, node: String) {
    VGraphEditor.editorImageRefused(url: url, node: node)
}

/// Nothing is known about the address: the browser has no connection.
@JS public func editorImageOffline() {
    VGraphEditor.editorImageOffline()
}

@JS public func setEditorVGL(text: String) {
    VGraphEditor.setEditorVGL(text: text)
}

/// Load a document the host fetched for `?src=`. `name` is the last
/// path segment of the source, which is where the document's name comes
/// from — the same role a picked file's name plays.
@JS public func openEditorDocument(text: String, name: String) -> Bool {
    VGraphEditor.openEditorDocument(text: text, named: name)
}

/// As `openEditorDocument`, for the bytes of a file, as a `Uint8Array`: a `.vglz` is no text.
@JS public func openEditorFile(bytes: JSObject, name: String) -> Bool {
    VGraphEditor.openEditorFile(bytes: bytes, named: name)
}

@JS public func setEditorStatus(text: String) {
    VGraphEditor.setEditorStatus(text: text)
}

// MARK: - Public API

@JS public func convertToDot(graph: String) -> String {
    let app = VGraphWasmApp()
    do {
        return try app.vithancoGraphToDot(graph)
    } catch let error {
        return "Error: \(error)"
    }
}

/// Produce the DOT for the host to lay out with Graphviz (decoupled path).
/// The host computes layout JSON from this DOT at JS top level and passes
/// it back to `renderGraphWithLayout` — keeping Graphviz off the nested
/// SwiftWasm→JS call path that corrupts the Emscripten module.
@JS public func dotForLayout(graph: String) -> String {
    let app = VGraphWasmApp()
    do {
        return try app.dotForLayout(graph)
    } catch let error {
        return "Error: \(error)"
    }
}

/// Render a graph to SVG, in the view it names (`defaultView`). Graphviz layout
/// runs in-process inside this wasm module (swiftGraphviz) — no host-computed
/// layout JSON needed.
@JS public func renderGraph(graph: String) -> String {
    let app = VGraphWasmApp()
    do {
        return try app.renderAsOpened(graph).rendered
    } catch let error {
        return "<svg><text x=\"10\" y=\"20\">Error: \(error)</text></svg>"
    }
}

/// Dark-mode variant of `renderGraph` (§11 of the Diagram Style Guide).
@JS public func renderGraphDark(graph: String) -> String {
    let app = VGraphWasmApp()
    do {
        return try app.renderAsOpened(graph, darkMode: true).rendered
    } catch let error {
        return "<svg><text x=\"10\" y=\"20\">Error: \(error)</text></svg>"
    }
}

/// SVG *and* the quality report, as `{"svg": …, "quality": [{part, severity, message}]}`.
///
/// Restored: this export existed as `renderGraphWithQuality` until 99c8d5c,
/// where the Graphviz-decoupling refactor reused its body for a layout
/// variant and dropped the quality half — leaving `App.renderGraphWrappedInJSON`
/// ("the shape JavaScript callers read") with no JavaScript caller.
/// `renderGraph` discards the report the editor already displays.
///
/// An empty `view` is the full model, even in a document that names a
/// `defaultView`. An unknown name returns the error listing the views.
@JS public func renderGraphWithQuality(graph: String, view: String) -> String {
    VGraphWasmApp().jsonOrError { app throws(VError) in
        try app.renderGraphWrappedInJSON(graph, view: view.isEmpty ? nil : view)
    }
}

/// `[{"name": …, "label": …}]` in document order; `[]` for a document without views.
@JS public func listViews(graph: String) -> String {
    VGraphWasmApp().jsonOrError { app throws(VError) in try app.listViewsJSON(graph) }
}

/// `{"vgl": …}`, the document with `node` decomposed, or `{"error": …}`.
@JS public func decompose(graph: String, node: String) -> String {
    VGraphWasmApp().jsonOrError { app throws(VError) in try app.decomposeWrappedInJSON(graph, node: node) }
}

/// A notation's self-describing Markdown, or `Error: …`.
///
/// The same document as the CLI's `describe` subcommand and the
/// `describe_notation` MCP tool. Without this export a wasm host can
/// render every notation but not explain one, which is the half a model
/// needs first.
@JS public func describeNotation(notation: String) -> String {
    VGraphWasmApp().describeNotation(notation)
        ?? "Error: notation '\(notation)' has no self-description content yet."
}

/// `{"text": …, "pictures": [{name, svg}]}` for the report called `name`
/// (`standard`, `review`, `findings`, `overview`, `details`), or `{"error": …}`.
/// `nodeTypes` (`"Pro, Con"`) are for `standard`, `overview` and `details`, `reach`
/// (`"upstream all"`) for `standard` and `details`. The pictures are named after
/// `pictures`: `"plan"` gives `plan-1.svg`. `""` leaves any of the three out;
/// without pictures nothing is laid out.
@JS public func report(name: String, graph: String, nodeTypes: String, reach: String, pictures: String) -> String {
    VGraphWasmApp().jsonOrError { app throws(VError) in
        let types = nodeTypes.split(separator: ",").map { $0.filter { $0 != " " } }
        return try app.reportWrappedInJSON(
            name, of: graph, nodeTypes: types, reach: reach.isEmpty ? nil : reach, pictures: pictures.isEmpty ? nil : pictures)
    }
}

@JS public func engineVersion() -> String {
    EngineVersion.current
}

@JS public func debugGraph(graph: String) -> String {
    do {
        return try VGraphWasmApp().debugReport(graph)
    } catch let error {
        return "Error parsing graph: \(error)"
    }
}

/// Lay out a graph (in-process Graphviz) and return position information as
/// text — node positions and edge paths.
@JS public func layoutGraph(graph: String) -> String {
    let app = VGraphWasmApp()
    do {
        let layoutedGraph = try app.layoutGraph(graph)

        var output = "=== LAYOUT RESULTS ===\n\n"

        output += "NODE POSITIONS:\n"
        for node in layoutedGraph.nodes {
            let label = try layoutedGraph.get(node: node, attribute: Attributes.Node.label)
            if let pos = try? layoutedGraph.get(node: node, attribute: Attributes.Node.layoutedPos) {
                output += "  \(label): (\(pos.x), \(pos.y))\n"
            } else {
                output += "  \(label): NO POSITION\n"
            }
        }

        output += "\nEDGE PATHS:\n"
        for edge in layoutedGraph.edges {
            let fromLabel = try layoutedGraph.get(node: edge.from, attribute: Attributes.Node.label)
            let toLabel = try layoutedGraph.get(node: edge.to, attribute: Attributes.Node.label)

            let points = (try? layoutedGraph.get(edge: edge.id, attribute: Attributes.Edge.layoutData))?.splinePoints ?? []
            let path = points.map { "(\($0.x), \($0.y))" }.joined(separator: " ")
            output += "  \(fromLabel) -> \(toLabel): \(path.isEmpty ? "NO PATH" : path)\n"
        }

        return output
    } catch let error {
        return "Error in layoutGraph: \(error)"
    }
}

@JS public func exportToVGL(graph: String) -> String {
    let app = VGraphWasmApp()
    do {
        return try app.exportToVGL(graph)
    } catch let error {
        return "Error in exportToVGL: \(error)"
    }
}
