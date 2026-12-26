# 1. Editor UI in WASM via ElementaryUI

Date: 2026-07-13, updated 2026-12-13

Build the editor as an **additive driving adapter inside `VGraphWasm`, using
ElementaryUI** — a SwiftUI-like reactive framework compiling to WASM via
JavaScriptKit, with explicit Embedded Swift support.

- **Additive, never replacing.** The pure engine functions (`renderGraph`,
  `renderGraphDark`, …) are untouched. `mountEditor` boots the ElementaryUI app
  into a host-supplied DOM node; `setEditorVGL` feeds it VGL from the host.
- **The editor owns UI, state and rendering.** Live preview is debounced-auto
  plus explicit render; parse failures are non-destructive (last-good SVG stays,
  error to the status line).
- **Saving lives inside**, driven from Swift. SVG save reuses the string the
  editor holds; PNG save drives the browser canvas and is therefore async.
- **The editor reads `?vgl=` and `#vgl=` itself**, so every host honours them. A
  thin JS bootstrap instantiates the module, calls `mountEditor`, and keeps only
  what Swift cannot do here, such as fetching `?src=`.
- **One wasm, with a clean source split.** The editor is its own SwiftPM target
  depending on the engine, so it never contaminates the engine's sources.
  Splitting into lean engine-only and engine+editor products is deferred until
  the size delta justifies it.
- **Vite is dev-only.** `build-wasm.sh` remains the canonical builder of the one
  wasm all three consumers use.

## Alternatives considered

- **Keep the UI in JavaScript.** Perpetuates a second implementation of
  domain-adjacent logic in JS, and forecloses the natural path to
  direct-manipulation editing reusing the Swift domain model. The whole point is
  to move the editor next to the model.
- **Plain Elementary (HTML string generation).** Only relocates the HTML
  template; it produces strings, not an interactive stateful editor.
- **elementary-dom (lower-level reactive DOM).** ElementaryUI sits on top of it
  with a SwiftUI-like state model and explicit Embedded support.

## Consequences

- **Plugins ship editor code they never call** (the one-wasm choice). Bounded:
  the wasm is bundled locally and instantiated once per session, so the extra
  size is a one-time parse cost. The source split keeps a lean engine-only
  product available as a `Package.swift` change, not a refactor.
- **First async path in the editor** (PNG save).
- **The WASM-owned DOM enables direct manipulation**
  ([0012](./0012-drag-to-connect.md)) — event-driven interaction on rendered
  nodes rather than geometric hit testing.
