# Changelog

What changes for people who draw with VGraph or build on it. Versions up to
1.3.2 are described on [GitHub](https://github.com/Vithanco/VGraph/releases).

## Unreleased

## 1.5.1

- The engine is now optimized for size: 4.8 MB instead of the 5.2 MB of 1.4.3, although it does more. In exchange, drawing a diagram takes up to 6% longer.

## 1.5.0

- A diagram and its images can be kept in one file, `.vglz`: choose **Save VGL with images** in the editor's File menu, or run `vgraph-cli vgl --input trip.vgl --output trip.vglz`. The editor and `vgraph-cli` open it with every image in place, those from websites included, and any zip program unpacks it into a normal folder. A zipped folder with one `.vgl` and its images opens the same way. A page that embeds the editor and has `?src=` passes the file's bytes to the new `openEditorFile` to open these.
- A diagram can show photos and drawings: write `images` after the notation, as in `vgraph meeting: IBIS, images { … }`, and any node can lead to an `Image` with its label as the caption: `node photo: Image "KCBY" [image: "photos/KCBY.jpg", imageSize: "160,160"]`. JPEG, PNG, GIF, WebP and SVG work. `vgraph-cli` reads the files from the folder of the VGL; in the editor, click the dashed box to choose the file, and drag the image's corner to resize it. An `https://` address loads when its box is clicked, and the diagnostics warn if no image is found there. An exported SVG contains its images, and the editor shows them again when it opens that SVG, also where the website or the file is gone. A page that embeds the editor needs the `__vgraphImages` object from `index.html`: without it the editor cannot load or remember images. For Swift: `NativePorts` takes a second type, `NullImages` where there are no images to read, and `DisplayPipeline.preLayoutSteps` is now a function.
- A diagram with a `vnotation` of its own and the `Annotation` extension can be opened again after it was saved.
- The editor keeps the file name of a diagram it restores after a reload: `trip.vgl` is saved as `trip.vgl` again, not as `vgraph-diagram.vgl`. An example you choose afterwards no longer takes over that name.
- IBIS has a **Decision**, drawn filled so it is easy to find on a large map. Change the type of the answer you chose: it stays where it is and keeps its pros and cons. A question with a Decision counts as answered. A `vnotation` that extends IBIS and declares its own `Decision` still works.
- A node's `description` shows while the pointer rests on the node, in the editor and in every SVG that a browser opens. In the editor, right-click a node and choose **Add description…** to write one.
- Large diagrams laid out by hand draw up to seven times faster, and two nodes that touch no longer make every line in the diagram run straight.
- A diagram can be laid out by hand: choose **Manual layout** in the editor's toolbar, or write `layout: manual;`. Every node then stays where you drag it, and a new one goes to a free spot near the node it hangs on. Switching back to **Auto layout** deletes the positions, after a warning.

## 1.4.4

- JavaScript hosts can decompose a node: `decompose(graph, node)` in the wasm module returns the updated document.
- Labels with a Windows line break or a control character no longer break the JSON that JavaScript hosts get for pictures, views and reports.
- A diagram can name the view it opens with: `defaultView: context` in the `vgraph` block. Hosts that draw a diagram without naming a view, such as Obsidian, VS Code, the editor and `vgraph-cli svg`, then show that view; without it they show the full model, as before. A name no `vview` has is an error that lists the views. The editor's view menu calls the diagram without a view **Full model** instead of **Default view**. Versions before this one cannot open a file with a `defaultView`. For Swift: `renderAsOpened` follows it, `renderGraph` without a view still draws the full model, and `VError.defaultViewIsFixed` is now `VError.fullModelIsFixed`.
- The `review` report shows a picture of the surrounding boxes for each box and statement it has something to say about. For Swift: `Review.report` is gone; `graph.report(.review)` replaces it.
- `vgraph report` without a name writes the new `standard` report: a picture of the whole diagram, a table of the nodes that matter most, then for each a picture and a table of everything that leads to it. For a BBS those are the benefits; in other notations choose them with `--type`.
- A node can carry a `description`, such as `[description: "Customers get an answer within an hour"]`. It is not drawn; the tables of a report show it in a **Description** column, which was called **Note**. It is the new name of `tooltip`, which is still read and is saved as `description`. Versions before this one cannot open a file with a `description`. For Swift: `Attributes.Node.tooltip` is now `Attributes.Node.description`.

## 1.4.3

- The `metagraph` of CRT, FRT and TRT no longer marks loops: it shows which types can be connected, not a diagram with loops.

## 1.4.2

- A view rule can reach as far as the edges go: `upstream all`, `downstream all`, `+all` and `expand all`.
- In the editor, right-clicking a node that something leads into offers **View what leads here**: it shows the node and everything upstream of it in a view of its own, or switches to that view if there is one already.
- In the editor, **Add successor** and **Add predecessor → Other type…** use the notation's own relationship where it has one for the chosen type, instead of drawing a red edge with a warning.
- CRT, FRT and TRT warn about an AND that joins fewer than two nodes, a node without a text of its own, and two nodes with the same text; a `vnotation` can run the same checks (`junctorsJoinSeveral`, `nodesHaveText`, `noRepeatedText`).
- For Swift: `logicalEdges` reads an edge and the junctors it passes through as one, with attributes to set and get, and `sentence(of:)` reads one aloud as If "…" and "…", then "…" in CRT, FRT and TRT.
- Inserting an AND or OR into an edge puts the edge's label, link and comments on the half at the result, since they are about the whole statement. Any other node still leaves them on the first half.
- A CRT, FRT or TRT can keep reservations in the diagram: `causeSufficiency: (open "Is that enough?")` on an edge or a node, one attribute per category, and `reviewed` for the wording last looked at. Versions before this one cannot open such a file.
- `vgraph report` writes a report as Markdown. `review` lists open and accepted reservations, and what changed since it was reviewed. `findings` lists what the quality checks found, each problem with a picture of the nodes around it. `overview` has one picture and one table, of the whole diagram or of the types given with `--type`. `details` has a picture and a table for each node of the given types, showing what leads to it, or as far as `--reach` says. `--output report.md` saves the pictures beside it. In JavaScript, `report(name, graph, nodeTypes, reach, pictures)` returns the text and the pictures as JSON; `pictures` is the name their files start with, or `""` for the text alone.
- For Swift: a `Report` holds headings, text, lists, tables and figures made from a diagram, and `VGraphApplication.write` turns it into Markdown with its pictures. A wiring of your own (`AppPorts`) now needs a parser that also reads a `reach`, and a `reportWriter`, such as `MarkdownReportWriter` from the new `VGraphMarkdown` library.
- CRT, FRT and TRT show their loops: the link that closes a loop is a thick, dashed, purple back link with a numbered marker, the rest of the loop is tinted, and hovering the marker lights the loop. The back link no longer pulls an effect down to the bottom of the tree. `loopMarkers: none` turns the markers and the tint off.
- In a CRT, a loop that keeps itself going without any root cause can be the core problem, as a whole. The quality report says how many undesirable effects it accounts for and which causes only feed it, and for any other loop which root cause stops it. A cause no longer counts what it reaches only through such a loop, so the core problem candidates of an existing tree can change. Hovering a loop's marker says which kind it is.
- In the editor, right-clicking a link on a loop in one of these trees offers **Make this the back link**, which decides where the loop is drawn as closing, and **Let Vithanco choose the back link** to undo that choice. In VGL it is `backLink: true` on the edge. Versions before this one cannot open such a file.
- A view can set how an edge looks: `edge a -> b [color: "#cc0000"]` in a `vview` stands for every edge from `a` to `b`. A back link chosen in a view is saved this way. Versions before this one cannot open such a file.
- An edge whose `dir` is not `forward`, `back`, `both` or `none`, such as `dir: Back`, is reported and drawn with its usual arrowhead, instead of losing it without a word. For Swift: `Attributes.Edge.dir` holds an `Attributes.Edge.Direction`.
- New notation `MindMap`: a `Topic` in the middle and a tree of `Node`s around it. The Topic's text is the heaviest, then that of the branches on it. Each branch has a colour of its own, and further out a thought is just its text on the line that leads to it.
- Two new layout directions put the root of a tree in the middle, in any notation: `layoutDirection: bothSides` draws half of its branches to the left, `radial` spreads them all around. The editor offers both under **Layout direction…**. Versions before this one cannot open a file that uses them.
- With `layoutDirection: bothSides`, lines without arrowheads or labels are drawn as even curves, unless the diagram sets `splines`.
- The Vithanco mark no longer sits on top of a line, its labels or its arrowheads, a link badge, or the guides, axis and years of a Timeline: it takes a corner that is free of them, or goes below the diagram.
- A year label or an axis that reaches past the edge of a Timeline is no longer cut off: the picture grows to hold it.
- A long year label in a Timeline is drawn on several lines instead of running into its neighbour.
- The text on cards with a type badge, as in IBIS, CRT or Impact Mapping, in the concepts of a Concept Map and in the stocks of a Causal Loop Diagram is slightly heavier, as the style guide asks. Such a node gets a little wider, so the layout of an existing diagram can shift.
- A Goal Tree has its Goal at the top, with what it needs below, instead of upside down. For the old picture, write `layoutDirection: topToBottom`.
- An Arithmetic `Equals` with a `backgroundColor` or `fontColor` of its own still shows whether the sum is right.

## 1.4.1

- The quality report says when Graphviz could not route an edge, which is then drawn as a plain line without arrowhead or label, and when nodes are drawn on top of each other.
- A view that names a node or group the diagram does not have gets a warning instead of being silently ignored.
- Each finding in a rendered quality report says whether it is about the model, the view or the drawing (`part` in the JSON).
- The quality report warns about an edge whose line winds back and forth across the diagram, usually around labels in its way.
- An edge's labels, including those at its ends, turn blue with its line when it is hovered or lit by a hovered neighbour.
- BBS (Benefit Breakdown Structure) uses necessary-condition logic, describes itself as the plan at the heart of a business case, and says for each edge type which end needs the other.
- A notation's description (`describe`) ends with an example diagram in VGL.

## 1.4.0

- Long edge labels wrap like the text in nodes, so they no longer widen the whole diagram.
- Edges take `fontsize` for their label, and their `fontname` takes the same fonts as a node's.
- Boxes fit their text more closely: text is measured character by character, including emoji, symbols, Chinese and Japanese.
- Chinese and Japanese text too long for one line breaks between characters.
- Long group labels stay inside their group, and long Japanese titles are no longer cut off.
- Timeline labels no longer gain extra spaces where they wrap.
- Diagrams no longer fail to render when an id is a word like `graph` or contains a hyphen, or when a label ends in a backslash.
- When a diagram cannot be laid out, the error says why, and the command line's warnings go to stderr, so they no longer end up in the SVG.
