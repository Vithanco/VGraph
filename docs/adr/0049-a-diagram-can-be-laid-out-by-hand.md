# 49. A diagram can be laid out by hand

Date: 2026-12-30

## Status

Accepted. Reverses the bet of
[0012](./0012-drag-to-connect.md) that layout stays the engine's job, for diagrams
that ask for it. Amends [0030](./0030-attributes-live-in-a-layered-property-store.md):
a position can be written by an author.

## Context

In Dialogue Mapping a group builds an IBIS map on a shared screen and treats it as
the agreed record. People remember where a topic sits. An engine that lays the
whole map out again after each edit takes that away: adding two nodes to a map of
ten moved all ten.

## Decision

**`layout` is `auto` or `manual`, for the whole diagram.** Every notation starts
with `auto` and may be switched. Only a manual diagram stores positions.

**A node has one [[Position]] or none**, and a view cannot give it another. Moving
a node while a view is shown moves it in the diagram. A view of a manual diagram may
itself be `auto`, to bring scattered nodes together; that arrangement is never
stored.

**Nothing moves but what the author moves.** A node without a position is put near
its parent, in the reading direction, at the nearest spot that covers no node or
edge. The editor stores that spot. A host that only shows the diagram works it out,
the same way each time.

**Switching to `manual` stores the positions on screen. Switching back deletes
them**, after a warning, since they may be an hour of a group's work. Undo restores
them. A position written into an `auto` diagram is ignored and reported.

**The drop decides, as in [0019](./0019-moving-elements-between-groups.md).** On a
node it connects. On empty space, in a manual diagram, it sets the position, and the
node joins the group it lands in.

**A position is the node's top left corner in points, counted right and down**, so
a node that gets a longer text grows away from it:

```
vgraph offsite: IBIS "Team offsite" {
    layout: manual;
    node where: Question "Where should we hold the offsite?" [position: "40,220"];
}
```

## Considered options

- **IBIS without automatic layout.** A map written as text, by a person or an AI,
  has no positions, so something has to arrange it.
- **The first drag switches to manual.** One slip would end the automatic layout.
- **Some nodes fixed, the rest arranged around them.** The rest would still move.
- **Positions per view**, as Compendium has them per map. A node would no longer be
  in the place the group knows.
- **Automatic layout that moves as little as possible.** It helps, but a place that
  usually holds is not one to rely on.

## Consequences

- Graphviz can keep given positions and route the edges (`neato`, overlap removal
  off). With overlap removal on, it moved fixed nodes too.
- It does not write a group's box in the wasm build, so VGraph works out group
  frames from their members.
- Finding a good spot for a new node is the hard part, and Graphviz is no help: in a
  trial it put one on top of an edge. VGraph looks for it itself.
- Text typed by hand is left as it is: the spots of nodes typed without a position
  are stored with the next command.
- Letting Graphviz route every line around every node takes seconds on a large map,
  and two touching nodes made it give up on all of them. Lines are drawn straight,
  and Graphviz gets only the ones that would cross a node, with the nodes in the way.
