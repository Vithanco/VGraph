# 43. A junctor is part of a logical edge

Date: 2026-12-24

## Status

Accepted. Adds a second use for the mark that
[0037](./0037-a-neighbourhood-follows-the-claims-a-node-is-part-of.md) removed as
`isJunctor`; hovering keeps `addsToNeighborhood`.

## Context

An AND is drawn as a node with edges of its own, so the engine saw three edges
where the author made one statement: "A and B together cause C". Whatever judges,
words or annotates a diagram has to put them together again, and the first check
that tried recognised junctors by the names of their types.

Two things are to be recorded per statement: how well it is supported, and what
a reviewer objected to. They need one place, with or without a junctor.

## Decision

**A [[Logical edge]] is an edge with every junctor it passes through.** It joins
one or more boxes to one result, and a plain edge is the simplest case. It is
worked out from the drawing and never stored: AND and OR stay nodes, and the
graph underneath stays points and arrows between two of them. Checks and
whatever else judges a statement ask for logical edges, so what is stored could
still change without them.

**Its attributes are those of the one edge at the result.** Every logical edge
has exactly one, no other logical edge shares it, and it stays when a cause is
moved, added or removed. So VGL needs nothing new, and an AND leading to two
effects is two logical edges with a value each. Inserting a junctor into an edge
therefore moves what the edge held to the half at the result, where inserting any
other node leaves it on the first half.

**The AND and OR types are the junctors.** They are defined once and every
notation uses them, so no type needs a mark that repeats its name. A `vnotation`
gets a junctor by naming its type `AndJunctor` or `OrJunctor`. `AND` and `OR`
count too, since saved Prerequisite Trees say `OR`.

**The result is where the arrow points.** An Evaporating Cloud and a BBS point
from an objective at what it needs, so theirs read backwards. Nothing uses them
yet: only the three cause-and-effect trees have sentences and reviews. The
Evaporating Cloud needs rework first, and that decides what direction it needs.

**How a logical edge reads aloud belongs to the notation.**
The three cause-and-effect trees have a wording; the others follow with
Vithanco/VGraph#170. An ADTree stays out although its logic is sufficient cause:
a Defense counters an Attack, it does not cause it.

## Considered options

- **Keep the attributes on the junctor where there is one.** Two places to look,
  and an AND with two effects would hold two statements in one.
- **Make it one stored edge with several causes.** Values could not end up on the
  wrong arrow and an AND with one cause could not exist. But the graph, VGL, the
  editor and every document would change, an edge type fixes one type of cause
  where joined causes often differ, and each fault it would prevent has a small
  fix where it occurs. Worth another look if values still get lost in editing, or
  if one feature after another has to treat junctors specially.
- **Mark the type with `connective: and`.** Built and taken out again: it said
  twice that an AND is an AND, only so that a `vnotation` could call its junctor
  something else.
- **Go by `addsToNeighborhood: all`.** An equation's `=` has that too and joins
  nothing.
- **A setting for the end that is the result.** Built and taken out again: no
  feature used it, and one answer per diagram does not fit an Evaporating Cloud,
  whose edges to Assumptions conclude nothing.

## Consequences

- A `vnotation` that calls its junctor `Either` has an ordinary box there.
- A Concept Map Relation is not a junctor: each of its pairs is its own
  [[Proposition]], so its edges stay separate logical edges.
- Turning an edge round, or deleting and redrawing the one at the result, takes
  the attributes to a different statement or loses them.
