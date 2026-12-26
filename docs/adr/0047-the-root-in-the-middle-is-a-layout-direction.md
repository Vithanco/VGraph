# 47. The root in the middle is a layout direction

Date: 2026-12-26

## Status

Accepted. Reuses the reversed edges of
[0042](./0042-a-loop-in-a-tree-is-drawn-with-a-back-link.md).

## Context

A Mind Map has its Topic in the middle. The old app drew that with `neato`, which
takes about three times the room of a two-sided tree and scatters the branches, so
the order they were written in is lost. Graphviz has no two-sided layout.

## Decision

**`bothSides` and `radial` are values of `layoutDirection`**, not settings of the
Mind Map. An author picks them where the other directions are picked, and any
notation can use them. A Mind Map starts with `bothSides`.

**`bothSides` gives Graphviz the left half reversed** and turns the lines round
again afterwards, as for a back link. The branches keep the order of the document
and are cut once, where both halves are closest to the same height.

**`radial` stands for `neato` with curved lines**, unless the author named an
engine or a line style.

## Considered options

- **`layoutEngine: neato` for radial**, which exists already. The editor does not
  offer it, and it says how instead of what.
- **Balancing by picking branches freely.** The halves would match better, but a
  branch would no longer be found where the document has it.
- **Two layouts, joined at the root.** Groups and edges between the halves would
  have to be routed by hand.

## Consequences

- A branch can change sides when another one grows.
- An edge between the halves is laid out like any other, so it can be long.
