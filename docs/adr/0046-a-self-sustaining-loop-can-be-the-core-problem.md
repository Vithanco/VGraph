# 46. A self-sustaining loop can be the core problem

Date: 2026-12-25

## Status

Accepted. Changes what counts as a root cause in a Current Reality Tree. How a
loop is drawn is [0042](./0042-a-loop-in-a-tree-is-drawn-with-a-back-link.md), and
neither reads the other's choices.

## Context

A root cause is a node without a cause beneath it. No node on a loop is one, so
today a loop can never be the [[Core problem]]. In a tree that is nothing but a
loop, the check even warns that no root cause was found.

Yet asking "why?" is how a root cause is found, and on a loop that keeps itself
going the answers go round for ever. Stopping at one of its nodes is arbitrary, so
the loop as a whole is the answer.

That is not true of every loop. In the tree that raised this:

- *Services fall short → voters look elsewhere → no stable majorities → problems
  stay unresolved → services fall short* needs only a Given from outside.
- *No wealth taxes → concentrated wealth → lobbying → no wealth taxes* also needs
  "Few voters push for taxing the rich". There "why?" does lead out of the loop.

## Decision

**A loop is self-sustaining if it keeps running without any root cause.** Assume
everything in the tree is true, take away the nodes that are root causes, and with
them every node left without support: a node needs one of its causes, an AND all of
them. Givens stay, since nobody can change them. A loop still whole after that is a
[[Self-sustaining loop]]. Any other is a [[Dependent loop]].

In practice the ANDs decide. A cause that enters a loop without one only adds to
it.

**A self-sustaining loop is a root cause, as one unit.** It accounts for every
undesirable effect on it or beyond it. Loops that share a node are one unit, and
they are joined only after the root causes are taken away, so a dependent loop
does not enlarge it.

**A cause gets no credit for what it reaches only through such a loop**, because
the loop would go on without it. The report lists it as feeding the loop.

**A dependent loop is not a root cause.** The report names the causes that would
each stop it alone. If there is none, because either of two would keep it going,
it says that several have to go. Dependent loops that share a node are listed one
by one, since different causes can stop them.

**A finding names a loop by its nodes, not by its marker's number.** The number
belongs to a view, and judging never reads one
([0029](./0029-one-model-many-views.md)).

**Both kinds are drawn alike.** The report tells them apart, and so does the text
shown on hovering a [[Loop marker]].

## Considered options

- **Every loop is a root cause.** Simpler to explain, but it names the loop where
  one cause outside it is what to change.
- **The bottom node of a loop is the root cause.** Which one is at the bottom is a
  choice of drawing.
- **Fold the loop into one node and judge that.** Same result for the count, but
  it hides the links where the loop could be broken.
- **Let the author mark the kind.** The tree already says it, and a mark could
  contradict it.
- **Draw the two differently.** One more thing to learn, and a loop's look would
  change after an edit elsewhere in the tree.
- **Use a Causal Loop Diagram instead.** It is built around loops, but has no AND,
  no Given and no undesirable effects, and this rule needs the first two.

## Consequences

- **The core problem of existing trees can change.** In the tree above, two causes
  led with 8 of 8 effects each. Now the services loop leads with 6, and they keep
  3 each.
- **Large tangles shrink to what drives them.** In an earlier version of that
  tree, 8 overlapping loops covered 15 nodes; 6 of them are self-sustaining.
- **The result is only as good as the tree.** A missing AND makes a loop look
  self-sustaining, and so does calling something a Given that could be changed.
- **Only tried on two versions of one tree**, and on small made-up ones.
