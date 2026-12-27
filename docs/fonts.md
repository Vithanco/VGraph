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
- **Weight, outside DM Sans.** Heavier text in another family is measured as regular,
  which is a little tight.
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

- **Graphviz has no widths for it**, and for other families only ASCII ones. Nodes
  are unaffected: each carries `fixedsize` with a width and height computed here.
  A label outside a node cannot be given a size (that takes an HTML label, and our
  Graphviz is built without the XML parser), so Graphviz asks VGraph how wide each
  line is, through its text layout plugin hook (`LabelWidths`). `vgraph dot` is for
  other people's Graphviz, which cannot ask, so it names Helvetica instead.
- **A group label is drawn in one style whatever the group's font**
  (`UppercaseLabelStyle.groupLabel`), so DOT for layout names that style as if it were a font.
  Only its width comes from there: the group's font size still sets the height kept
  free for it.
- **An edge label is wrapped like a node's text**, to the same `maxNodeWidth`,
  because Graphviz lays it out as a node of its own. Its size fits closely enough
  for the edge to run into its own label, hence the padding in `DotExporter`.
- **Getting it to a renderer is a delivery problem.** Browsers fetch it via the
  `@import` in `SVGBuilder.dmSansFontImportCSS()`. Rasterisers cannot — see
  `fonts/README.md` for what they need instead and why.

## Serialization

`<FontFamily>;<Size>` — `Helvetica;12`, `Verdana;14.5`. A bare `12` means the
default family (DM Sans) at that size.
