// VGraphWasm smoke harness — Phase 0 safety net.
//
// Loads the built website/Package/VGraphWasm.wasm via the PackageToJS-generated
// index.js entry point, then exercises the four layout-free @JS functions for
// every built-in notation plus a `vnotation extends` fixture.
//
// Phase 1 (struct-only registry + reflection refactor) and Phase 3 (Embedded
// flip) must both keep this green. Failures here mean the WASM build's wire
// surface has changed.
//
// The three layout-dependent functions (renderGraphWithLayout,
// renderGraphWithLayoutDark, layoutGraphWithLayout) require a host-computed
// Graphviz JSON they aren't exercised here; they're covered by manual browser
// checks against website/index.html.

import { describe, test, expect, beforeAll } from 'vitest';
import { instantiate } from '../../website/Package/instantiate.js';
import { defaultNodeSetup } from '../../website/Package/platforms/node.js';
import { fixtures, dynamicNotationFixture, viewsFixture } from './fixtures.js';

let api;

beforeAll(async () => {
  // Use the PackageToJS-emitted Node platform setup (the default index.js is
  // browser-only — see website/Package/index.js). VGraphWasm declares zero
  // JS-side imports (see bridge-js.d.ts: `Imports = {}`).
  const instantiateOptions = await defaultNodeSetup({});
  const { exports } = await instantiate(instantiateOptions);
  api = exports;
});

// Sanity: the four expected entry points are exposed.
test('WASM exports the expected layout-free @JS functions', () => {
  for (const fn of ['convertToDot', 'dotForLayout', 'debugGraph', 'exportToVGL']) {
    expect(typeof api[fn]).toBe('function');
  }
});

// A host names the engine it loaded by this, so a support question can be answered.
test('engineVersion is a release number or the next patch marked -dev', () => {
  expect(api.engineVersion()).toMatch(/^\d+\.\d+\.\d+(-dev)?$/);
});

// Each notation × each layout-free function → non-empty, non-Error output.
for (const [notation, vgl] of Object.entries(fixtures)) {
  describe(notation, () => {
    test('convertToDot produces valid DOT', () => {
      const dot = api.convertToDot(vgl);
      expect(dot, `convertToDot(${notation}) output`).toBeTruthy();
      expect(dot.startsWith('Error:'), `convertToDot(${notation}) error: ${dot}`).toBe(false);
      expect(dot).toMatch(/digraph|graph/i);
    });

    test('dotForLayout produces valid DOT', () => {
      const dot = api.dotForLayout(vgl);
      expect(dot, `dotForLayout(${notation}) output`).toBeTruthy();
      expect(dot.startsWith('Error:'), `dotForLayout(${notation}) error: ${dot}`).toBe(false);
      expect(dot).toMatch(/digraph|graph/i);
    });

    test('debugGraph reports parsed nodes and edges', () => {
      const debug = api.debugGraph(vgl);
      expect(debug, `debugGraph(${notation}) output`).toBeTruthy();
      expect(debug.startsWith('Error'), `debugGraph(${notation}) error: ${debug}`).toBe(false);
      expect(debug).toMatch(/Nodes:\s*2/);
    });

    test('exportToVGL preserves the notation name', () => {
      const vglOut = api.exportToVGL(vgl);
      expect(vglOut, `exportToVGL(${notation}) output`).toBeTruthy();
      expect(vglOut.startsWith('Error'), `exportToVGL(${notation}) error: ${vglOut}`).toBe(false);
      expect(vglOut).toContain(notation);
    });
  });
}

// Dynamic notation path — must survive the closure-registry refactor.
describe('vnotation extends', () => {
  test('convertToDot accepts a dynamic notation', () => {
    const dot = api.convertToDot(dynamicNotationFixture);
    expect(dot, 'convertToDot(dynamic) output').toBeTruthy();
    expect(dot.startsWith('Error:'), `convertToDot(dynamic) error: ${dot}`).toBe(false);
  });

  test('exportToVGL round-trips a dynamic notation', () => {
    const vglOut = api.exportToVGL(dynamicNotationFixture);
    expect(vglOut, 'exportToVGL(dynamic) output').toBeTruthy();
    expect(vglOut.startsWith('Error'), `exportToVGL(dynamic) error: ${vglOut}`).toBe(false);
    // Either preserves vnotation or applies it (registers MyNotation): either way the output references it.
    expect(vglOut).toMatch(/MyNotation/);
  });
});

// A notation's self-description comes from the notation, not from a graph.
describe('describeNotation', () => {
  test('describes a built-in notation', () => {
    const markdown = api.describeNotation('IBIS');
    expect(markdown.startsWith('# IBIS'), `describeNotation(IBIS): ${markdown.slice(0, 80)}`).toBe(true);
    expect(markdown).toContain('## Node types');
  });

  test('reports a notation it does not know', () => {
    expect(api.describeNotation('DoesNotExist').startsWith('Error:')).toBe(true);
  });
});

describe('decompose', () => {
  const document = `vgraph g: C4 "G" {
    node alice: Person "Alice";
    node bank: SoftwareSystem "Bank";
    edge alice -> bank "logs in";
}`;

  test('returns the updated document', () => {
    const { vgl, error } = JSON.parse(api.decompose(document, 'bank'));
    expect(error).toBeUndefined();
    expect(vgl).toContain('group bank: SoftwareSystem "Bank"');
    expect(vgl).toContain(': Container "Change Me"');
    expect(vgl).toContain('"logs in"');
  });

  test('a node that cannot be decomposed is an error', () => {
    expect(JSON.parse(api.decompose(document, 'alice')).error).toContain("'decompose' is not available on 'alice'");
  });
});

describe('views', () => {
  test('listViews returns name and label in document order', () => {
    expect(JSON.parse(api.listViews(viewsFixture))).toEqual([
      { name: 'first', label: 'First View' },
      { name: 'second', label: 'Second View' },
    ]);
  });

  test('report returns the text with its pictures, or an error', () => {
    const crt = 'vgraph t: CRT "T" { node a: Changeable "A" [clarity: (open "Which A?")]; }';
    expect(JSON.parse(api.report('review', crt, '', '', '')).text).toContain('- Clarity\n  - open: Which A?');
    const findings = JSON.parse(api.report('findings', 'vgraph t: IBIS "T" { node q: Question "Q"; }', '', '', 'plan'));
    expect(findings.pictures[0].svg).toMatch(/^<svg /);
    expect(findings.text).toContain(`](<${findings.pictures[0].name}>)`);
    const details = JSON.parse(api.report('details', crt, 'UndesirableEffect, Changeable', '+1', 'plan'));
    expect(details.text).toContain('### A\n');
    expect(details.pictures[0].name).toBe('plan-1.svg');
    expect(JSON.parse(api.report('details', crt, 'Changeable', '', '')).pictures).toEqual([]);
    const bbs = 'vgraph t: BBS "T" { node b: Benefit "B"; node c: BusinessChange "C"; edge c -> b; }';
    expect(JSON.parse(api.report('standard', bbs, '', '', 'plan')).pictures).toHaveLength(2);
    expect(JSON.parse(api.report('review', fixtures.ConceptMap, '', '', '')).error).toContain('can be reviewed');
    expect(JSON.parse(api.report('a "b"', crt, '', '', '')).error).toContain('no report \'a "b"\'');
  });

  test('listViews is empty for a document without views', () => {
    expect(JSON.parse(api.listViews(fixtures.ConceptMap))).toEqual([]);
  });

  test('renderGraphWithQuality with an empty view name is the full model', () => {
    const byDefault = JSON.parse(api.renderGraphWithQuality(viewsFixture, ''));
    expect(byDefault.svg).toBe(api.renderGraph(viewsFixture));
  });

  test('renderGraph and renderGraphDark open a document in the view it names', () => {
    const naming = (view) => `vgraph t: ConceptMap "Views" { defaultView: ${view}; node n1: Concept "C1"; node n2: Concept "C2"; }
vview one { include node n1; }`;
    expect(api.renderGraph(naming('one'))).toContain('id="node-n1"');
    expect(api.renderGraph(naming('one'))).not.toContain('id="node-n2"');
    expect(api.renderGraphDark(naming('one'))).toContain('id="node-n1"');
    expect(api.renderGraphDark(naming('one'))).not.toContain('id="node-n2"');
    expect(JSON.parse(api.renderGraphWithQuality(naming('one'), '')).svg, 'an empty name is the full model').toContain('id="node-n2"');
    expect(api.renderGraph(naming('nope'))).toContain("no view 'nope'");
  });

  test('renderGraphWithQuality with a view name draws that view', () => {
    const view = JSON.parse(api.renderGraphWithQuality(viewsFixture, 'first'));
    const byDefault = JSON.parse(api.renderGraphWithQuality(viewsFixture, ''));
    expect(view.svg).toContain('<svg');
    expect(view.svg).not.toBe(byDefault.svg);
    expect(view.quality).toEqual(byDefault.quality);
  });

  test('an unknown view is an error that lists the views', () => {
    const result = JSON.parse(api.renderGraphWithQuality(viewsFixture, 'nope'));
    expect(result.error).toContain("no view 'nope'");
    expect(result.error).toContain('first, second');
  });
});
