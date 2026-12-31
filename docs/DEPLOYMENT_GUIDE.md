# VGraph — Deployment Guide

The engine ships as one npm package, `@vithanco/vgraph`, and everything
else takes it from there: the Vithanco website, the plugins, the MCP servers and
anyone's page through a CDN. It holds three deliverables:

1. **The editor** — `index.html`, which mounts the ElementaryUI editor from
   `Package/VGraphWasm.wasm` and renders VGL → SVG live. This is what end users
   interact with.
2. **The library** — `vgraph.js` (+ `.d.ts`), a JS wrapper over the same engine,
   for callers who want to render or convert VGL programmatically rather than
   mount the UI.
3. **The embed** — `Package/embed.js`, one script tag that turns the VGL blocks
   on any page into diagrams.

## Deploying

`just release` and `just publish` put a new version on npm
([releasing.md](./releasing.md)). The website pins that version in its own
`package.json` and stages the editor from `node_modules/@vithanco/vgraph`, so a
new engine reaches the site when the website moves its pin. The version is the
engine version (GLOSSARY.md); the library has no version of its own.

## Embedding the editor

`index.html` loads `./Package/index.js` relative to itself, so the two just need
to be served together. Embed with an iframe:

```markdown
<iframe src="/vgraph/index.html" width="100%" height="720"
        style="border:1px solid #e0e0e0;border-radius:8px;"
        title="VGraph Editor"></iframe>
```

Seed a specific graph two ways:

- `?vgl=<url-encoded VGL>` — the document itself. Read by the editor, so every
  embedding host inherits it. Note the ceiling: the query travels in the HTTP
  request line, which CDNs cap around 8 KB, so a diagram much over ~5 KB of VGL
  cannot be linked this way.
- `?src=<path or https URL>` — a *reference* to a `.vgl`, `.vglz` or
  `.vithanco.svg` file, fetched by the page, which hands its bytes to `openEditorFile`. No size limit, and the document takes the file's
  name, which is what a later Save writes under.

### Keeping a diagram

Two things stop work disappearing, and both are the host page's to provide or
withhold:

- **`#vgl=<url-encoded VGL>`** — the same document-in-a-URL as `?vgl=`, but in
  the fragment. The browser never sends a fragment to the server, so it escapes
  the request-line cap that makes `?vgl=` unable to carry a larger diagram, and
  the diagram stays out of access logs. This is what the File menu's **Copy
  link** mints. Read by the editor itself, so every host gets it.
- **Autosave** — the editor writes the current VGL after every edit and restores
  it on the next visit, but only through `window.__vgraphDraft` (see
  `index.html`), which owns the `localStorage` calls. That indirection is not
  ceremony: `localStorage` *throws* where site data is switched off rather than
  returning nothing, and the wasm build cannot catch a JS exception. A host that
  omits the object simply has no autosave.
- **Images** — a diagram names its images, and a page cannot read the folder they
  are in. `window.__vgraphImages` (see `imageShelf` in `index.html`) keeps the ones a
  reader picked in IndexedDB and fetches a web address when its reader clicks it. A
  host that omits it shows dashed boxes until its reader opens a saved SVG or a
  `.vglz`, which bring their images along. An image is remembered per document name, so a renamed
  VGL asks for its images again.

A document named in the URL always wins over a restored draft — including a
`?src=` that has not finished fetching — because a link has to show the same
diagram to everyone who follows it (`EditorCore.documentToOpen`).

**Calling into the editor from a host page:** `mountEditor` returns before the
editor exists. ElementaryUI paints the tree afterwards, and the textarea's
`.onAppear` then renders the document. A call that lands in between — a
`setEditorVGL`, a `setEditorStatus` — either tears the half-built tree down or is
overwritten by that render. Wait for a rendered diagram (`#vg-editor-preview
svg`), which cannot appear until that render has run; `whenEditorReady` in
`index.html` is the reference implementation.

`?src=` lives in `index.html` rather than in the editor, because fetching is
asynchronous and this build cannot invoke a Swift `JSClosure` (see the header of
`VGraphWasm/VGraphEditor/Editor.swift`). A host that replaces `index.html` with
its own boot code therefore inherits `?vgl=` but **not** `?src=` — copy
`loadSource` across if you need it.

What `?src=` will fetch: same-origin on any scheme, another origin only over
`https:`. Requests carry no credentials and no referrer, so a cross-origin
source — `raw.githubusercontent.com`, say, which any public repo can serve —
learns nothing about the visitor. When the document did come from elsewhere, the
status line names that origin, so a stranger's diagram doesn't read as one of
yours.

## Embedding diagrams with a script tag

```html
<script type="module" src="https://cdn.jsdelivr.net/npm/@vithanco/vgraph@1/Package/embed.js"></script>
<pre class="vgl">vgraph demo: IBIS "My Graph" { … }</pre>
```

Every `pre.vgl`, `code.language-vgl` (a Markdown ```` ```vgl ```` fence; its
`<pre>` goes too) and `<vgl-diagram>` becomes a diagram, including ones added
later. A block is swapped for a `<vgl-diagram>` carrying its attributes, since a
`<pre>` cannot host a shadow root. The engine loads with the first diagram, and
only once. Diagrams follow `prefers-color-scheme`; `data-theme="light"` or
`"dark"` pins one. A block that does not parse shows the error in its place.

- **Bundled.** The Package glue imports `@bjorn3/browser_wasi_shim` by bare
  name, which resolves only through an import map like `index.html`'s, and a
  third-party page has none. So `build-wasm.sh` bundles `VGraphWasm/Embed/embed.js`
  with the glue and the shim (esbuild, from the root `package.json`). The glue
  fetches `VGraphWasm.wasm` relative to the bundle's own URL: the two need only
  sit side by side, on any origin that sends CORS headers for both.
- **Shadow DOM.** The SVG's styles use unscoped selectors (`.vgraph-node`,
  `svg:has(#node-x:hover) #edge-y`). In the page they would restyle the host's
  own elements, and two diagrams with the same node ids would answer each
  other's hovers. In a shadow root each diagram's styles and ids are its own.
- **The font import moves to the page.** Chromium ignores `@font-face` inside a
  shadow root, so the SVG's Google Fonts `@import` becomes one `<link>` in the
  document head. `embed.js?fonts=none` leaves it out, and the page makes no
  request to Google; the diagrams fall back to Helvetica. It is on the URL
  because a font is loaded for the whole page, not for one diagram.

`scripts/stage-npm-package.sh` copies `Package/` whole and refuses an
unoptimized wasm.

## Using the library

```javascript
import VGraphLib from '@vithanco/vgraph';

const vgraph = new VGraphLib();
await vgraph.init();

vgraph.render(vglText)     // VGL → SVG
vgraph.toDot(vglText)      // VGL → DOT
vgraph.exportVGL(vglText)  // VGL → normalized VGL
```

The package README has the whole API, including `init`'s options.

## Serving notes

- `.wasm` must be served as `application/wasm`.
- The WASM and library are large and rarely change:
  `Cache-Control: public, max-age=31536000, immutable` for a versioned `Package/`.
- CORS only matters if the assets are on a different origin than the page.
- Rendering runs entirely in the browser's WASM sandbox — no server-side
  processing, and no data leaves the page.

## Troubleshooting

- **Editor doesn't appear** — check the console, and confirm `Package/index.js`
  and `VGraphWasm.wasm` are served next to `index.html` with the right MIME type.
- **Rendering fails or looks wrong** — the editor's diagnostics box shows parse
  errors and quality warnings, such as an edge type the notation doesn't allow.
- **Import errors** — ES modules only, so `<script type="module">` and correct
  relative paths.
