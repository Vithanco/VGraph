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

**A node type says that it is a junctor**, with `connective: and` or `or`. A
`vnotation` can say so too.

**A diagram says which end of an edge is its result**, with `resultEnd`. A BBS
points from an objective at what it needs, most others at the result. Without
this a junctor that fans out looks like one with a single input. It is one answer
for the whole diagram, which is too coarse for an Evaporating Cloud, whose edges
to Assumptions and to the Conflict conclude nothing. How that notation models its
logic is itself in doubt, so nothing is built around it here.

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
- **Derive the connective from `addsToNeighborhood: all`.** An equation's `=` has
  that too and joins nothing.
- **Derive the result end from the diagram's logic.** A Prerequisite Tree and an
  Evaporating Cloud share theirs and point opposite ways.

## Consequences

- A `vnotation` type merely named `AND` or `OR` is no longer taken for a junctor:
  `redundantJunctor` skips it until it has a `connective`.
- A Concept Map Relation is not a junctor: each of its pairs is its own
  [[Proposition]], so its edges stay separate logical edges.
- Turning an edge round, or deleting and redrawing the one at the result, takes
  the attributes to a different statement or loses them.
