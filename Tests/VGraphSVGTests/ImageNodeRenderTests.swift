import App
import Foundation
import TestSupport
import Testing
import VGraph

@Suite("Drawing an image")
struct ImageNodeRenderTests {

    /// One GIF of 3 by 2, whatever is asked for but "gone.gif".
    private struct OneImage: VForReadImages {
        static let bytes = [UInt8](Data(base64Encoded: "R0lGODlhAwACAIAAAP8AAAAAACwAAAAAAwACAAACAoRRADs=")!)
        func image(at address: ImageAddress) -> ImageFile? { address.name == "gone.gif" ? nil : ImageFile(Self.bytes) }
    }

    private func draw(_ attributes: String, label: String = " \"KCBY\"", interactive: Bool = false) throws -> String {
        let app = VGraphApplication(ports: NativePorts(logger: FailingOnGraphvizMessages(), images: OneImage()))
        let vgl = """
            vgraph meeting: IBIS, images {
                node kc: Answer "KC"
                node photo: Image\(label) [\(attributes)]
                edge kc -> photo
            }
            """
        return try app.renderGraph(graph: app.parseGraph(vgl), sourceVGL: vgl, interactive: interactive).rendered
    }

    private func image(in svg: String) -> [String: String] {
        guard let tag = svg.firstMatch(of: /<image ([^>]*)>/)?.1 else { return [:] }
        return Dictionary(tag.matches(of: /([a-z]+)="([^"]*)"/).map { (String($0.1), String($0.2)) }, uniquingKeysWith: { a, _ in a })
    }

    @Test("Given an image without a size, when drawn, then it is in the SVG at its own size, with its caption")
    func drawsAtItsOwnSize() throws {
        let svg = try draw(#"image: "a.gif""#)
        let shown = image(in: svg)
        #expect(shown["width"] == "3")
        #expect(shown["height"] == "2")
        #expect(shown["href"] == ImageFile(OneImage.bytes)?.dataAddress)
        #expect(svg.contains(">KCBY</text>"))
        #expect(!svg.contains("a.gif\" "), "the drawing must not link to the file")
    }

    @Test("Given an image with a size, when drawn, then that is its size, and the layout makes room for it")
    func drawsAtTheAuthorsSize() throws {
        let svg = try draw(#"image: "a.gif", imageSize: "300,200""#)
        #expect(image(in: svg)["width"] == "300")
        #expect(image(in: svg)["height"] == "200")
        let height = try #require(svg.firstMatch(of: /<svg [^>]*height="([0-9.]+)"/).flatMap { Double($0.1) })
        #expect(height > 220)
    }

    @Test("Given a wide caption, when drawn, then the image is in the middle above it")
    func centresTheImage() throws {
        let shown = image(in: try draw(#"image: "a.gif", imageSize: "20,20""#, label: " \"A caption wider than the image\""))
        #expect(try #require(shown["x"].flatMap { Double($0) }) > 30)
    }

    @Test("Given an image that is not found, when drawn, then a box of the same size names the file")
    func drawsWhatIsMissing() throws {
        let missing = try draw(#"image: "photos/gone.gif", imageSize: "300,200""#)
        #expect(!missing.contains("<image"))
        #expect(missing.contains(">gone.gif</text>"))
        #expect(missing.contains("vgraph-missing-image"))
        let found = try draw(#"image: "photos/a.gif", imageSize: "300,200""#)
        #expect(try viewBox(of: missing) == viewBox(of: found))
        #expect(!(try draw(#"image: "gone.gif", imageSize: "20,20""#)).contains(">gone.gif</text>"), "no room for the name")
    }

    @Test("Given the editor's drawing, then an image has a corner to resize it by, and an exported one does not")
    func offersACorner() throws {
        #expect(try draw(#"image: "a.gif""#, interactive: true).contains(#"class="vgraph-image-corner""#))
        #expect(!(try draw(#"image: "a.gif""#)).contains("vgraph-image-corner"))
    }

    @Test("Given an image in the drawing, when its VGL is read back, then the document is the one that was drawn")
    func keepsTheDocument() throws {
        let svg = try draw(#"image: "a.gif""#)
        let app = VGraphTestApp()
        guard case .document(let vgl, _) = app.recognize(svg) else {
            Issue.record("no document")
            return
        }
        #expect(vgl.contains(#"image: "a.gif""#))
        #expect(!vgl.contains("base64"))
    }

    @Test("Given a saved drawing, when read back, then it hands over each image under the address the document has for it")
    func handsOverItsImages() throws {
        let app = VGraphTestApp()
        let address = #"photos/a & "b".gif"#
        let svg = try draw(#"image: "photos/a & \"b\".gif""#)
        let images = app.recognize(svg).images
        #expect(images.keys.map { $0.written } == [address])
        #expect(images.values.first?.type == "image/gif")
        #expect(app.recognize(try draw(#"image: "gone.gif""#)).images.isEmpty)
    }

    @Test("Given a document that only writes about an image, when read back, then its text is not taken for one")
    func textIsNoImage() throws {
        let gif = image(in: try draw(#"image: "a.gif""#))["href"].map { String($0) } ?? ""
        let tag = #"<image data-image=\"b.gif\" href=\"\#(gif)\"/>"#
        let svg = try draw(#"image: "a.gif", description: "\#(tag)""#, label: " \"\(tag)\"")
        #expect(VGraphTestApp().recognize(svg).images.keys.map { $0.written } == ["a.gif"])
    }
}
