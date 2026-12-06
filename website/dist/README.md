# VGraph JavaScript Library

A small JavaScript library for rendering and converting Vithanco Graph Language
(VGL) in the browser. It wraps the VGraph WebAssembly engine and exposes a simple
programmatic API. Graphviz layout is compiled **into** the WASM module (in-process),
so there is no separate Graphviz/CDN dependency to load.

> Looking for an interactive editor UI (text area + live preview + examples)?
> Use the editor page (`index.html`) instead — it mounts the whole editor from
> WASM. This library is for programmatic use: calling `render`/`toDot`/`exportVGL`
> from your own code.

## Drop-in embed

No code: one script tag renders every `<pre class="vgl">` on the page.

```html
<script type="module" src="https://cdn.jsdelivr.net/npm/@vithanco/vgraph@1/Package/embed.js"></script>
<pre class="vgl">vgraph demo: IBIS "My Graph" {
  node q1: Question "What should we do?";
}</pre>
```

Also `code.language-vgl` and `<vgl-diagram>`; `data-theme="light|dark"` pins
a diagram's theme, and `embed.js?fonts=none` skips the Google Fonts request.

## Quick start

```html
<script type="module">
  import VGraphLib from 'https://cdn.jsdelivr.net/npm/@vithanco/vgraph@1/vgraph.js';

  const vgraph = new VGraphLib();
  await vgraph.init();

  const svg = vgraph.render(`vgraph demo: IBIS "My Graph" {
    node q1: Question "What should we do?";
    node a1: Answer "Option A";
    edge q1 -> a1;
  }`);
  document.getElementById('output').innerHTML = svg;
</script>
```

The page needs an import map for the WASI shim the WASM glue depends on:

```html
<script type="importmap">
{ "imports": { "@bjorn3/browser_wasi_shim": "https://cdn.jsdelivr.net/npm/@bjorn3/browser_wasi_shim@0.4.2/dist/index.js" } }
</script>
```

## API

### `new VGraphLib()`
Create an instance.

### `async init({ wasmPath }): Promise<VGraphLib>`
Initialize the engine. `wasmPath` (default: the `Package/` directory beside
`vgraph.js`) points at the engine. Must be called before any other method.

### `render(vglText): string`
VGL → styled SVG. Throws on parse/render failure.

### `toDot(vglText): string`
VGL → Graphviz DOT.

### `exportVGL(vglText): string`
Parse and re-export VGL (normalized round-trip).

### `debug(vglText): string`
Human-readable graph stats for debugging.

### `engineVersion(): string`
The engine version this library loaded: `1.3.0` for a release, `1.3.1-dev`
between releases.

## What the package holds

`vgraph.js` and `vgraph.d.ts` (this library), `Package/` (the engine and the
drop-in `embed.js`), `index.html` (the editor page, which loads `./Package/`),
this README and `VGL_GUIDE.md`. The package version is the engine version.

## Serving notes

- `.wasm` must be served as `application/wasm`; `.js` as ES modules.
- Serve each version from its own path (as the npm CDNs do) and cache it as `immutable`.
- CORS headers are only needed if the assets are on a different origin than the page.
- All rendering happens in the WASM sandbox in the browser; nothing is sent to a server.

## Compatibility

Modern browsers with ES-module + WebAssembly support (Chrome/Edge 90+, Firefox 89+,
Safari 15+).

## Versioning

Semantic versioning. Within a major version, the WASM exports, the JS API
(`init`/`render`/`toDot`/`exportVGL`), and existing VGL syntax remain stable.

## Reference & support

- **VGL language guide:** `VGL_GUIDE.md`
- **Issues:** https://github.com/Vithanco/VGraph/issues
- **Source:** https://github.com/Vithanco/VGraph
- **License:** Apache-2.0 (`LICENSE`); third-party components, including
  Graphviz under EPL-2.0, are listed in `NOTICE`
