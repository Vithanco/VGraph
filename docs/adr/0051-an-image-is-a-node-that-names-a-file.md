# 51. An image is a node that names a file

Date: 2026-12-30

## Status

Accepted. Keeps [0022](./0022-a-vnotation-carries-its-icons.md)'s refusal of embedded
raster images in VGL, and of any artwork drawn as part of the diagram's own markup.

## Context

Dialogue Mapping puts photos and screenshots on the map: the attendee, the sketch from
the whiteboard. Compendium keeps them as files beside the map. Without them a converted
map loses part of the record.

## Decision

**`images` after the notation's name adds one node type, `Image`,** to any notation, as
`Annotation` does. Any node may lead to an image and nothing leads on from it. Its label
is the caption.

```
vgraph meeting: IBIS, images {
    node kc: Answer "KC Burgess Yakemovic"
    node photo: Image "KCBY" [image: "Linked Files/KCBY.jpg", imageSize: "160,160"]
    edge kc -> photo
}
```

**The VGL names the image, the drawing contains it.** A photo as text is several times
the size of the whole map, so it stays out of a file people edit. A browser that shows an
SVG as a picture loads nothing the SVG only links to, so an exported SVG holds its images.
It is also the one file to pass on: the editor takes the images out of it again, for this
document alone, since a drawing can claim anything about a website's image.

**A `.vglz` keeps the VGL and its images in one file**, to edit further: a zip with one
`.vgl` and the images where that says they are, so that unpacking it gives the folder the
command line reads. Images from the web lie in `web/`, for the day the website is gone.
VGraph reads compressed ones, since Finder and Compendium make them, and does not
compress its own: photos hardly shrink. A diagram without images stays a `.vgl`, which
every editor opens and Git compares.

**The size drawn is in the VGL, and starts as the image's own.** The layout then needs
no file: a reader without it sees the same arrangement, with a dashed box where the image
belongs.

**The host finds the image**, through an outbound port: the command line in the folder of
the VGL, the browser editor in what its user picked. Neither follows a path out of the
folder. A document that could name any file would copy it into an SVG that is sent on.

**A web address is loaded only when the reader asks for it**, in the editor. Opening a
diagram must not tell a website who reads it. The command line and the servers never load
one: a server that fetches whatever a document names can be sent to places only it can
reach.

**JPEG, PNG, GIF, WebP and SVG.** These showed in Chromium, WebKit, Firefox and in
`rsvg-convert`. HEIC and TIFF showed in WebKit only, AVIF not in `rsvg-convert`. What a
file is comes from its bytes, not its name.

## Considered options

- **An image in the box of any node.** It would touch every node style, and the
  converted maps have the image as a node. It can still be added.
- **Only web addresses.** They break, need a connection, and Compendium's images are files.
- **`.svgz` for the one file.** Chromium, WebKit and Firefox do not open one from disk.
- **Unpacking with the browser's own `DecompressionStream`.** It answers later, which the
  editor cannot wait for, and the command line would need a second reader. Reading,
  writing and saving archives adds 50 KB to a module of 5 MB.
- **One size limit for all images.** The author needs to say what matters on the map.

## Consequences

- An SVG image inside a diagram is drawn as an image, so nothing in it runs.
- Half of the websites tried forbid other pages to copy their images. The editor then
  asks for the file.
- A large photo starts large, and makes a large SVG.
- A saved SVG holds only the images of the view it shows.
