# 44. Reservations are stored in the diagram

Date: 2026-12-24

## Status

Accepted. Builds on
[0043](./0043-a-junctor-is-part-of-a-logical-edge.md).

## Context

A review with the eight Categories of Legitimate Reservation produces doubts, and
most of them can't be settled on the spot. Kept in a chat they are lost: the next
review raises the same ones again, and nobody sees which part of a tree has been
looked at. An answer also goes out of date when the tree changes.

## Decision

**A [[Reservation]] is an attribute of the box or [[Logical edge]] it doubts, one
attribute per category.** All are content, so a view can't change them.

| On a box | On a logical edge |
|---|---|
| `clarity` | `clarity` |
| `entityExistence` | `causalityExistence` |
| `additionalCause` | `causeSufficiency` |
| | `causeEffectReversal` |
| | `predictedEffectExistence` |
| | `tautology` |

**It holds a list of [[Hunch]]es, each with its own state.** A doubt often starts
with several guesses at what is behind it, and only later does one or more turn
out to matter. A hunch has a state, a text and, once there is one, an answer. A
doubt nobody can explain yet is an entry without a text: `(open)`.

**VGL gets a list as a kind of value**, because people read and edit these files:

```
edge time -> progress [
  causeSufficiency: (
    accepted "Too much to do",
    open "Working on the wrong things",
    dismissed "Too many interruptions" because "Hardly any since we moved"
  )
];
```

In code a reservation is a type of its own. The attribute store, which keeps
text, holds the same list as the file, so there is one format and one reader.

| State | Meaning |
|---|---|
| `open` | nobody has decided yet |
| `accepted` | it is right, and the tree still has to be fixed |
| `answered` | a fair doubt, but the tree is right; the answer says why |
| `dismissed` | not relevant; kept so that it isn't raised again |

Once the tree is fixed, the accepted hunch is deleted. The state of the whole
reservation is worked out from its hunches: open while one of them is. Accepting
one closes no other, since several may matter.

**`reviewed` holds the wording that was last looked at**, on a box or a logical
edge. If today's wording differs, everything recorded there needs another look;
nothing is deleted. For a box it includes the causes leading into it, because "it
has no other cause" stops being true when one is removed. The order of causes
doesn't count. It is written as a list too, close to how the sentence reads:
`(if "A" and "B", then "C")`, or `("C", from "A" and "B")` for a box.

**The engine stores, compares and lists; it never judges.** It raises no
reservation and settles none. It shows that a hunch is answered, not that a cause
is proven, because it can't tell evidence from an anecdote. A person or an
[[Assistant]] raises hunches, and only a person settles them.

**It covers CRT, FRT and TRT**, the notations whose logical edges have a sentence.
Elsewhere these attributes give a warning and the file still opens. So do they on
an edge that leads into a junctor, where they would belong to no statement.

**They are shown in a review report, not in the drawing.** It is Markdown and lists
each sentence with its reservations and their hunches: what is open, what is
accepted but not fixed yet, and what needs another look. It is made from the
diagram on request and never stored, so it can't go out of date. Other reports
will follow; each is a function from a graph to Markdown, and what they share is
worked out when there is a second one.

## Considered options

- **One entry per category.** Two guesses that end differently would share a state.
- **A plain string with separators, or JSON in a string.** The first is a second
  small language with characters a text may not contain. In the second every quote
  is escaped, and the browser build has no `Codable` to read it.
- **A separate list of reservations beside the graph**, or a file of its own. It
  would have to point at boxes and edges, and break when they are renamed or
  redrawn.
- **A `support` value (untested, plausible, evidenced) per logical edge.** It
  repeats what the states and `reviewed` already say, and could contradict them.
- **Recording who raised or settled a hunch.** The history of the file has that.

## Consequences

- Older versions of VGraph refuse a file with these attributes ("Attribute not
  found"), so whoever opens a reviewed tree needs the new one.
- The parser, the exporter, the highlighting and the VGL guide learn the list.
- The review report is not the [[Quality report]], which holds what the checks
  found. A reservation never appears as a finding.
- Deleting and redrawing the edge at the result loses its reservations, as 0043
  says of all its attributes.
- Correcting a typo in a box asks for another look at everything that quotes it.
  The engine can't tell a typo from a change of meaning.
