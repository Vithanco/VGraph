import Testing

@testable import VGLanguage
@testable import VGraph

@Suite("Images in VGL")
struct ImageVGLTest {

    private func parse(_ source: String) throws -> VGraph {
        try VGraphParser(logger: NoOpLogger()).parse(source: source)
    }

    private func meeting(_ image: String, notation: String = "IBIS, images", type: String = "Image") -> String {
        """
        vgraph meeting: \(notation) {
        \tnode who: Question "Who took part?"
        \tnode kc: Answer "KC"
        \tnode photo: \(type) "KCBY"\(image)
        \tedge who -> kc
        \tedge kc -> photo
        }
        """
    }

    private func warnings(_ source: String) throws -> [String] {
        try Notations.analyzeQuality(graph: parse(source)).warnings.map { $0.message }.filter { $0.contains("KCBY") }
    }

    @Test("Given an image with its size, when parsed and exported, then both come back as written")
    func roundTrips() throws {
        let graph = try parse(meeting(#" [image: "photos/KC 1.jpg", imageSize: "160,120.5"]"#))
        let photo = Node(rawValue: "photo")
        #expect(graph.imageAddress(of: photo) == .file("photos/KC 1.jpg"))
        #expect(try graph.get(node: photo, attribute: Attributes.Node.imageSize).size == VSize(width: 160, height: 120.5))
        #expect(try warnings(meeting(#" [image: "photos/KC 1.jpg"]"#)).isEmpty)

        let exported = try VGLExporter().export(graph: graph)
        #expect(exported.contains("vgraph meeting: IBIS, images"))
        #expect(exported.contains(#"image: "photos/KC 1.jpg""#))
        #expect(exported.contains(#"imageSize: "160,120.5""#))
        #expect(try VGLExporter().export(graph: parse(exported)) == exported)
    }

    @Test(
        "Given a document with a notation of its own and extensions, when saved, then it leaves the extensions' types to them and opens again",
        arguments: [" extends IBIS", ""])
    func besideAnOwnNotation(extends base: String) throws {
        let source = """
            vnotation Own\(base) {
                node type: Reference [nodeStyle: withCategory, backgroundColor: "#c9dff2", category: "Reference"]
                edge type: refers  from: Reference  to: Reference
            }
            vgraph m: Own, Annotation, images "M" {
                node r: Reference "R"
                node s: Reference "S"
                node photo: Image "KCBY" [image: "a.jpg"]
                node note: Annotation "N"
                edge r -> s
                edge r -> photo
                edge s -> note
            }
            """
        let exported = try VGLExporter().export(graph: parse(source))
        #expect(!exported.contains("node type: Image") && !exported.contains("node type: Annotation"))
        #expect(!exported.contains("shows__") && !exported.contains("annotates__"))
        #expect(exported.contains("edge type: refers"))
        #expect(try VGLExporter().export(graph: parse(exported)) == exported)
    }

    @Test("Given images beside annotations, when parsed, then any node may lead to an image, and an image to nothing but a note")
    func nothingLeadsOn() throws {
        let graph = try parse(meeting("", notation: "IBIS, images, Annotation"))
        let types = graph.edgeTypes.filter { $0.to == Notations.Images.image }.map { $0.from }
        #expect(types.contains(Notations.Ibis.NodeTypes.question))
        let onward = Set(graph.edgeTypes.filter { $0.from == Notations.Images.image }.map { $0.to })
        #expect(onward == [Notations.Annotation.annotation, Notations.Annotation.warning])
    }

    @Test("Given a size that is no size, when parsed, then it is refused")
    func refusesASize() throws {
        for size in ["160", "0,10", "-5,10", "a,b"] {
            #expect(throws: VError.self) { try ImageSize.fromString(size) }
        }
    }

    @Test("Given an address, when read, then only a file below the folder or an https address counts")
    func staysInTheFolder() {
        for file in ["a.jpg", "photos/a.jpg", "photos\\a.jpg", "a..b.jpg", "./a.jpg"] {
            #expect(ImageAddress(file) == .file(file))
        }
        #expect(ImageAddress("https://example.com/a.jpg?x=1") == .web("https://example.com/a.jpg?x=1"))
        #expect(ImageAddress("https://example.com/b/a.jpg?x=/1")?.name == "a.jpg")
        for other in [
            "", "/etc/passwd", "../a.jpg", "photos/../../a.jpg", "photos\\..\\a.jpg", "~/a.jpg", "C:\\a.jpg", "file:///a.jpg",
            "http://example.com/a.jpg", "data:image/png;base64,AAAA", "\\\\server\\a.jpg", "https://",
        ] {
            #expect(ImageAddress(other) == nil, "\(other)")
        }
    }

    @Test("Given an image that cannot be shown, when checked, then the report says why")
    func reports() throws {
        #expect(try warnings(meeting("")) == [#""KCBY" names no image: add [image: "photo.jpg"]"#])
        #expect(
            try warnings(meeting(#" [image: "../a.jpg"]"#))
                == [#""KCBY" names an image that is neither a file below the diagram's folder nor an https address"#])
        #expect(
            try warnings(meeting(#" [image: "a.jpg"]"#, notation: "IBIS", type: "Answer")).filter { $0.contains("image") }
                == [#""KCBY" has an image, but only a node of the type Image shows one: add images after the notation's name"#])
    }
}
