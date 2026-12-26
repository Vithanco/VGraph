# 48. A Mind Map's branches are coloured as they are drawn

Date: 2026-12-26

## Status

Accepted. Builds on
[0047](./0047-the-root-in-the-middle-is-a-layout-direction.md).

## Context

With every Node in the same grey, only the lines say which thoughts belong
together. Authors could colour a branch by hand, but would have to do it again for
every Node they add. Graphviz's own curves bend one line and leave the next one
straight, and none can end on the line under a text.

## Decision

**A branch's colour comes from its place in the document** and is worked out for
each drawing. It is never written into the VGL, and what the author says about an
element wins.

**The place is recorded before a view hides anything**, as for a back link
([0042](./0042-a-loop-in-a-tree-is-drawn-with-a-back-link.md)), so that hiding a
branch does not recolour the ones after it.

**Lines in `bothSides` are drawn by VGraph** between where Graphviz put the nodes,
which are moved within their column to the edge that faces the centre. Lines with
an arrowhead or a label keep Graphviz's path, because those were placed along it.

## Considered options

- **Colours stored as attributes when a branch is added.** They would stay put, but
  only for diagrams made in the editor, and every VGL file would be full of them.
- **`splines: curved` for `bothSides`**, as for `radial`. Tried: the bends are uneven
  and the lines end beside the text, not on its underline.

## Consequences

- Putting a branch before others changes their colours; adding one at the end does not.
- Two branches share a colour from the ninth on.
- An edge given one of the branch colours by hand gets that colour's dark
  counterpart in dark mode, in any notation.
