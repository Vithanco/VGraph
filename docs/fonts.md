# Font System

VGraph only supports fonts it can measure without platform APIs, which is why
`FontFamily` is a closed enum rather than a string. Each family has a table of
character widths (`GlyphWidths`) that `TextSizeEstimator` sizes text from on
every platform, and that line breaking uses too. An average character width is
no substitute: the error grows with the text and depends on its letters, so some
boxes came out loose and others tight.

What the tables leave out:

- **Kerning.** It is worth about 1pt a side, nearly always on the roomy side.
- **Characters the tables lack.** The viewer draws them in a font we cannot know.
  Emoji, symbols and CJK get the widest seen in browsers (`FallbackWidths`);
  other letters count as an average one, which is loose for Arabic and Hebrew
  and tight for Hindi.
- **The installed font.** Where the viewer lacks the family and another is
  substituted, the fit is only as good as the substitute.

Japanese and Chinese have no spaces to break at, so a run too wide for a line is
cut between characters, keeping punctuation with its text. Only then, and into as
few lines as possible, since any cut may fall inside a word. Thai has no spaces
either, but may only break between words, which takes a dictionary: it stays on
one line.

`just font-widths` rebuilds the tables; needed after `just fonts`, and a test
fails if it was forgotten.

## DM Sans is the default, and is not like the others

`FontFamily.default` is DM Sans. It is the one family that is neither web-safe
nor known to Graphviz, which is deliberate but has consequences:

- **Graphviz doesn't know it**, and warns on every use that it is falling back
  to Times metrics. So the DOT sent for layout names Helvetica (`DotExporter`,
  `graphvizSpelling`): its 0.55 is closer to DM Sans's 0.54 than Times' 0.50.
  Node text is unaffected: every node carries `fixedsize` with a width and
  height computed here, and its label is left empty in that DOT since Graphviz
  could only mis-measure it. What Graphviz sizes itself — edge labels, group
  labels and the graph title — it sizes with Helvetica metrics. The SVG still
  names DM Sans. What remains is a warning for each non-ASCII character in
  those labels, which Graphviz measures byte by byte: too narrow for CJK and
  emoji, so edge labels and the title are filled out with spaces.
- **An edge label is wrapped like a node's text**, to the same `maxNodeWidth`,
  because Graphviz lays it out as a node of its own. It cannot be given a size as
  a node is (that takes an HTML label, and our Graphviz is built without the XML
  parser), so it gets the lines to measure, in the font they are drawn in. That
  fits closely enough for the edge to run into its own label, hence the padding
  in `DotExporter`.
- **Getting it to a renderer is a delivery problem.** Browsers fetch it via the
  `@import` in `SVGBuilder.dmSansFontImportCSS()`. Rasterisers cannot — see
  `fonts/README.md` for what they need instead and why.

## Serialization

`<FontFamily>;<Size>` — `Helvetica;12`, `Verdana;14.5`. A bare `12` means the
default family (DM Sans) at that size.
