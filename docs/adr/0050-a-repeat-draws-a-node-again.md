# 50. A repeat draws a node again

Date: 2026-12-30

## Status

Proposed. Build it only if a real map, laid out by hand
([0049](./0049-a-diagram-can-be-laid-out-by-hand.md)), still needs it. One case study
of Dialogue Mapping ended with 2 repeats among 526 nodes.

## Context

Once nodes stay put, a discussion that comes up again far away needs a long edge
across the map. Compendium's *transclusion* shows the same node in several places
instead, and an edit in one shows in all.

The model already has what is true: one node with two parents. Only the drawing lacks
a second place.

## Decision

**A [[Repeat]] is a setting of the edge** that leads to the node, for a node of any
type:

```
edge city -> budget [repeat: folded; repeatPosition: "520,340"];
```

The node exists once, so everything that judges sees the plain diagram, and an edit
inside a repeat edits the original. Deleting a repeat deletes its edge.

**It folds like a group.** `folded` shows the node alone, `unfolded` a frame around
the node and everything under it, arranged as in the original. It exists only in the
[[View graph]]: a node belongs to one group, so a repeat cannot be one. A repeat
inside itself stays folded.

**`repeatPosition` is the repeated node's own spot, not an offset**, so moving the
original does not move its repeats. Without one, as in an `auto` diagram, the spot is
worked out.

**An unfolded repeat is drawn on top of what is in its way**, because nothing else
may move. What it covers is a drawing finding in the quality report.

**The original and every repeat carry the same mark**: a small copies icon and the
number of appearances, "3×", in a grey pill on the node's bottom border. The icon
sets it apart from the "×3" of an [[Edge bundle]]. IBIS keeps its warning about
a node with two parents.

## Considered options

- **A second node that points to the first.** Every check would have to know that it
  is not real.
- **Repeating always everything.** Each addition to the original would need room at
  every repeat.
- **Repeats for loops** were turned down in
  [0042](./0042-a-loop-in-a-tree-is-drawn-with-a-back-link.md), since one idea then
  appears as two boxes. Here the author asks for that.
