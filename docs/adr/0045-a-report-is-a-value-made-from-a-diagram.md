# 45. A report is a value made from a diagram

Date: 2026-12-25

## Status

Accepted. Builds on [0029](./0029-one-model-many-views.md) and
[0044](./0044-reservations-are-stored-in-the-diagram.md), which left open what
reports share until there was a second one.

## Context

The first Vithanco app had four reports, and they show what people asked of one:

| Old report | What it held | Today |
|---|---|---|
| Known Issues | each problem with a picture of the nodes around it | the [[Quality report]] has the messages, no pictures |
| Key Diagram | one picture and one table of the chosen node types | missing |
| Detailed Report | for each node of a type: a picture of what leads to it, and tables of those nodes | missing |
| Meta Model | the notation's types | `describeNotation` |

VGraph has added the review report since. All five are headings, text, lists,
tables and pictures of part of a diagram.

In the old engine a report *was* the Markdown writer: it held the graph, the
output folder and the table of contents, and each call added to it. So nothing
could be tested without a folder, pictures were written halfway through, and
Markdown leaked into the table columns.

## Decision

**A report is a function from a graph to a `Report` value.** The value says what
the reader is told. It knows no Markdown, file or layout.

**Each step has its place in the hexagons:**

| Step | Where |
|---|---|
| graph → `Report`, one function per report | core, `Domain/Reporting/`; App if it measures |
| the order: parse, make, draw the figures, write | App, `VGraphApplication.report` |
| lay out and draw a figure | the existing `ForLayoutAGraph` and `ForRenderAGraph` |
| `Report` → text | a new driven port, `ForWriteAReport` |
| Markdown | its adapter, a new target `VGraphMarkdown` |
| name and save files | the driver: CLI, browser, plugins |

Markdown is behind a port because the core names no output format; VGL, DOT and SVG
are adapters for the same reason. The port has one method:

```swift
public protocol VForWriteAReport {
    /// `pictures`: a file name per figure, in reading order; empty leaves figures out.
    func write(_ report: Report, pictures: [String]) -> String
}
```

It receives names, not drawings, so the writer never learns what a picture is.
`NativePorts` and `ParseOnlyPorts` both wire the Markdown writer; the second can
write any report that doesn't measure, without its figures.

**A `Report` is a title and blocks:**

| Block | Holds |
|---|---|
| section | a title and blocks; its depth gives the heading level |
| paragraph | text |
| list | entries, each with entries of its own |
| table | a header and rows |
| figure | a caption and the graph to draw |

Text is a run of plain, strong or linked pieces. All of it is taken literally, and
only the writer escapes, so an author's `*` can't turn into formatting.

**A table is made from elements and columns.** A column is a title and a function
from an element to text, so a computed value (how many causes lead here) is a
column like any other. Elements come in declaration order.

**A figure carries the graph it draws**, and a report makes as many as it needs
while it runs, in loops and conditions like any other block. The graph can be:

- the diagram, whole or through one of the author's [[View]]s;
- the diagram, narrowed by [[Subset rule]]s: "this node and all that leads to it";
- a changed copy, such as one with a root cause marked in red;
- one the report made up, such as a summary with a box per node type and a count.
  It starts from `excerpt(of: [])`, an empty diagram that keeps the notation and its
  extensions. It drops the layout direction, which has to be set again. Its nodes
  must be put in the root group: one added to no group is laid out but not drawn,
  and nothing says so.

**The report applies the view, not the App.** `displaying(view:)` returns the graph to
draw, so a figure needs neither rules nor a view name. Rules go through a view too,
added to a copy under a name VGL can't spell, so [[Derived edge]]s and folding work as
they do there.

The App lays out and draws a figure's graph as given. `renderGraph` can't be used for
that: it always applies a view, and `view: nil` returns to the model, which would lose
the settings of the view the report chose. So a report skips that step and shares the
rest. The diagram's title is left out, since it would repeat under every picture beside
its caption.

**A report describes a picture and never draws it.** Describing needs no port, since a
figure is data. The planned reports go by the graph alone, as in "split this above 30
nodes", so they get no port either.

**A report that has to measure takes the existing layout port.** "Split this if it
comes out too wide" needs positions, which `ForLayoutAGraph` returns. Text wrapping
and node sizing come before layout and are the App's (`DisplayPipeline.full(layout:)`),
so such a report lives in the App, takes the port as a parameter and still returns
plain figures. The other reports stay in the core.

A picture that is no graph, such as a bar chart, would be another kind of figure with
a drawing port of its own, added when a report needs one.

**The App draws, the host saves.** The result is the Markdown and the drawings it
points to. The host names the files, or asks for no figures, which needs no layout
engine unless the report measures. Those figures aren't even made, since narrowing a
large diagram hundreds of times takes seconds. A figure that can't be drawn fails the
report with its error rather than leaving a gap.

**One entry point, by name.** It sits on `VGraphApplication` beside `renderGraph`,
which every driver already calls. There is no driving port, since those belong to
the editor's actors; if the editor offers reports, the method joins the toolbar's
`ForManageADocument`. The CLI has `vgraph report <name>`, JavaScript has `report`. A
report that doesn't suit the diagram throws the reason, so it is worded once. So does
a parameter the report doesn't take: ignoring it would look like an answer.

| Report | Parameters | Replaces |
|---|---|---|
| `standard` | node types (default: the notation's own), reach (default `upstream all`) | |
| `review` | | the review report, with a picture of what is around each box and statement it comments on |
| `findings` | | Known Issues; model findings only |
| `overview` | node types | Key Diagram |
| `details` | node types, reach (default `upstream all`) | Detailed Report |

Without node types, `overview` shows the whole diagram. `details` has to be given some,
because a picture for every node is rarely what was meant. A type the notation doesn't
have is refused, though a view only warns about one: a report is asked for once, and an
empty one would look like an answer. A reach is written as in a view, so the VGL parser
reads it (`ForParseAGraph.reach`).

`standard` is the one to hand to a reader who asks for nothing in particular, and what
the CLI writes when no name is given: the whole diagram, then a table of the nodes that
matter most and the details of each. Which nodes those are is the notation's to say
(`reportedNodeTypes`), so a report for BBS needs no code of its own and no BBS word in
the reports: BBS names its Benefits. A notation that names none has to be given types,
as `details` has.

These list nodes by name, type and description, and leave out a column that would
be empty. An AND or OR is drawn but has no row, since it has nothing to say by itself,
unless its type was asked for.

`describeNotation` stays as it is: it is about a notation, not a diagram.

**Reports are never stored and carry no date.** The same diagram gives the same
text, so a report kept in git changes only when the diagram does. A host may add
a date.

## Considered options

- **A Markdown function in the core**, with no port. Less code, and `Review` and
  `NotationMarkdown` do it today. But nothing would stop Markdown reaching the
  reports again, which is what went wrong in the old engine.
- **A reporting hexagon that makes the reports too.** They need only the graph, its
  views and its checks, all in the core, and would have to be wired for nothing.
- **Giving every report a drawing or layout port.** Only a report that measures gains
  from it. The others would need a layout engine even when the host wants no figures,
  and a fake one in their tests.
- **A new port for measuring figures, or a second method on `ForRenderAGraph`.** The
  layout port already answers the question. Drawing comes after layout, so the SVG
  adapter would have to call the layout engine itself. A method there is right only for
  what the renderer alone knows, such as the size of the finished picture.
- **A figure that carries rules or a view name** for the App to apply. It would put
  how a graph is narrowed into the report, and a made-up graph has nothing to narrow.
- **Each report writes its own Markdown**, as the review report does now. The
  second one already needs its escaping, headings and tables again.
- **Letting authors write reports in VGL**, a `vreport` beside `vview`. Named
  reports with parameters cover all that was asked for so far. Blocks and rules are
  plain values, so a syntax can be added on top.
- **Editing through the table**, which the old columns were prepared for. A report
  is for reading; the editor changes diagrams.
- **A table of contents.** Most Markdown readers build one from the headings.

## Consequences

- `Review` keeps its data and loses its Markdown. `ReviewTest` compares the whole
  text, so it shows that the move changed nothing.
- The writer is the only place that has to be right about escaping: `|` in a table,
  and a line that starts with `1.` or `-`, which the review report doesn't escape.
- `NotationMarkdown` stays in the core as an exception. It could move behind the same
  port later.
- Metrics (Vithanco/VGraph#130) get a place to appear once they exist.
- The glossary gains **Report**: a document for readers, made from a diagram on
  request. The review report is one. The Quality report is not; it is what the
  checks return, and `findings` presents it.
- Figures are numbered, so a new one early in a report renames those after it.
