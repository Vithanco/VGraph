# 42. A loop in a tree is drawn with a back link

Date: 2026-12-23

## Status

Accepted. Builds on the loop search and `loopMarkers` of
[0028](./0028-loops-are-found-over-nodes-shortest-first-and-capped.md), which
keeps deciding what a Causal Loop Diagram marks.

## Context

A Current Reality Tree reads upwards from causes to effects, but its effects can
feed back into their causes, and those loops are often what the tree is about.
Drawn like any other links, they are hard to see:

- **A link that closes a loop looks like any other.** Only its direction, down
  instead of up, gives it away.
- **The layout engine decides where a loop closes.** Graphviz reverses some link
  to rank the nodes, and which one means nothing to the author. In the tree that
  raised this, a result of the main argument, "Norm-rejecting parties gain
  governing power", was put at the very bottom, as if it were a root cause.

No link of a loop is *the* back link by logic. Which one reads as "and this feeds
back" depends on the story the author tells.

## Decision

**A back link is the link where a loop is drawn as closing.** It runs against the
diagram's direction, so that everything else can run along it. Taking all back
links away leaves no loop.

**It is presentation.** `backLink` is a [[Presentation attribute]] of an edge, so
a [[View]] may choose another. The edge keeps its meaning and direction: [[Claim]]s,
[[Quality check]]s, the [[Core problem]] and loop detection never read it. A loop
has no bottom, so where it is cut must not decide what counts as a root cause.

**How it looks:**
- The back link is thick, dashed and purple. A colour, style or width the author
  set on the link itself stays, since it may carry a meaning.
- Every other link on a loop gets one lighter purple tint, always, because an
  exported or printed diagram has no hover.
- A [[Loop marker]] sits **on the back link**, or just beside it where the line is
  too short, one per back link rather than one per loop: an arrow in the loop's direction around a number, so that text and
  reports can point at it. There is no R or B, since every link here means "leads
  to" and the letter would never change. Numbers follow the order of the back links
  in the document and are not stored, so they can shift when a loop is added.
- Hovering a marker lights up every loop that closes there and fades the rest. In
  a Current Reality Tree its text says whether they are self-sustaining
  ([0046](./0046-a-self-sustaining-loop-can-be-the-core-problem.md)).
- `loopMarkers` is on (`all`) or off (`none`) here; `independent` picks among
  loops, not back links, so it is not offered. Off removes the markers and the
  tint. The back link stays highlighted, since the reader still has to notice that
  it runs the other way.

**The author chooses, the engine offers a default.** "Make this the back link" is
in the menu of a link on a loop, and hidden on any other. The chosen link takes
over from the back link of the loops it closes. If that leaves another loop
unbroken, that loop keeps its back link or gets a default one. It can't keep one
that also closes every loop of the chosen link, which would then close nothing
and not be drawn. One undo takes all of it back.

**The default** is the set of links that leaves the fewest nodes without any
cause, then has the fewest links, then puts the effects the tree leads up to
highest (undesirable ones in a Current Reality Tree, desirable ones in the others);
declaration order settles a tie. Finding the best set is NP-hard, so past a
budget an approximation will do, as long as the same document always gives the
same answer.

**Only a choice is stored.** The default is worked out on each render and never
written, since a document holds what somebody set
([0030](./0030-attributes-live-in-a-layered-property-store.md)). So a default may
move when the tree changes, and a chosen back link does not.

**A view that hides a back link shows the loop closing all the same.** An edge is
hidden only when one of its ends is, and then a dotted [[Derived edge]] stands for
the hidden stretch ([0029](./0029-one-model-many-views.md)). The derived edge that
stands for the back link is that view's back link: purple and marked, but dotted,
since it is still not a link of the model. A view that turns derived edges off
shows no loop there, so it marks none.

**The layout engine receives a back link reversed**, and the drawing turns its
arrow round again. The engine then ranks the nodes as the author meant.

**A notation opts in.** The Current Reality, Future Reality and Transition Tree
do; the last two already describe a virtuous cycle. A Prerequisite Tree does not:
a loop there is obstacles waiting for each other, more likely a mistake than a
finding. Nor does a Causal Loop Diagram, which has no direction for a link to run
against.

## Considered options

- **Repeat the node at the bottom**, with matching tags or a line joining the two
  copies. Every arrow then points up, but one idea appears as two boxes, and the
  joining line is as long as the back link it replaces.
- **Exempt the back link from ranking** (`constraint: false`). It is routed after
  everything else is placed, and wound through both trees tried.
- **Markers in the middle of the loop**, as in a Causal Loop Diagram. A tree's
  loops are long and narrow, so the middle is often taken: in the first mock-up a
  marker covered a label.
- **One marker per loop.** Overlapping routes make many loops out of one idea: 8
  loops in the first tree close at 3 back links.
- **A colour per loop.** Loops share links, which would need several colours at
  once, and the other strong colours already stand for node types.
- **Leave the choice to the engine alone.** On that tree the default differed
  from the links picked by hand: tidy, but not the author's story.
- **Fold the loop into one node.** The tree gets simpler, but the node has no claim
  of its own, and the links where the loop could be broken disappear. Not done
  automatically; kept as an idea for a later "Fold this loop" command.
- **"Change direction" for this.** That reverses the claim, not the drawing.

## Consequences

- **The tint says that a link is on a loop, not on which one.** Where loops
  overlap, only hovering separates them, so print cannot.
- **A number can stand for several loops** that close at the same place.
- **The default rule is tried on two versions of one tree.** Check it on other
  trees before relying on it.
