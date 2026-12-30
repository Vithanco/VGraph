import EditorCore
import Testing
import VGraph

@testable import App

@Suite("Images in the editor")
struct ImageCommandTest {
    private func session(_ attributes: String = #" [image: "photos/a.jpg", imageSize: "200,100"]"#) throws -> TestSession {
        try makeTestSession(
            vgl: """
                vgraph demo: IBIS, images "Demo" {
                  node kc: Answer "KC";
                  node photo: Image "KCBY"\(attributes);
                  edge kc -> photo;
                }
                """)
    }

    private func rows(_ id: String, _ session: TestSession) -> [String] {
        EditorCore.menu(for: id, in: session).filter { [.chooseImage, .setImageSize].contains($0.id) }.map { $0.title }
    }

    @Test("Only an image offers to choose the file and set the size")
    func menuRows() throws {
        let s = try session()
        #expect(rows("photo", s) == ["Choose image…", "Image size…"])
        #expect(rows("kc", s) == [])
        #expect(rows(s.rootGroupId(), s) == [])
        #expect(s.drawnImageSize(of: "kc") == nil)
        #expect(throws: VError.commandUnavailable(.chooseImage, target: "kc")) { try s.setImage(of: "kc", to: "a.jpg", size: nil) }
        #expect(throws: VError.commandUnavailable(.setImageSize, target: "kc")) { try s.setImageSize(of: "kc", to: "10,10") }
    }

    @Test("Given an image that is not found, then its size is the one written, and 140 by 100 without one")
    func drawnSize() throws {
        #expect(try session().drawnImageSize(of: "photo") == VSize(width: 200, height: 100))
        #expect(try session("").drawnImageSize(of: "photo") == VSize(width: 140, height: 100))
    }

    @Test("Given a chosen image, when set, then the document names it with its own size, in one step")
    func choosing() throws {
        let s = try session("")
        let before = try s.exportVGL()
        try s.setImage(of: "photo", to: "KCBY 1.jpg", size: VSize(width: 640, height: 480))
        #expect(s.imageAddress(of: "photo") == .file("KCBY 1.jpg"))
        #expect(try s.exportVGL().contains(#"image: "KCBY 1.jpg""#))
        #expect(try s.exportVGL().contains(#"imageSize: "640,480""#))
        _ = try s.undo()
        #expect(try s.exportVGL() == before)
    }

    @Test(
        "A size is typed as two numbers, or as a width that keeps the proportions",
        arguments: [
            ("300,200", "300,200"), ("300 × 200", "300,200"), ("300x200", "300,200"), ("300 x 200.5", "300,200.5"), ("50", "50,25"),
        ])
    func typedSize(text: String, expected: String) throws {
        let s = try session()
        try s.setImageSize(of: "photo", to: text)
        #expect(try s.exportVGL().contains("imageSize: \"\(expected)\""))
    }

    @Test("A width typed alone never gives a size the document cannot hold")
    func widthOfAnExtremeImage() throws {
        let s = try session(#" [image: "a.jpg", imageSize: "3000,20"]"#)
        try s.setImageSize(of: "photo", to: "30")
        #expect(try s.exportVGL().contains(#"imageSize: "30,1""#))
        let narrow = try session(#" [image: "a.jpg", imageSize: "20,3000"]"#)
        #expect(throws: VError.imageSizeRefused("1e308")) { try narrow.setImageSize(of: "photo", to: "1e308") }
    }

    @Test("Two different files with one name get two names, and the same file keeps the one it has")
    func freeAddress() throws {
        func image(_ width: UInt8) throws -> ImageFile {
            try #require(ImageFile(Array("GIF89a".utf8) + [width, 0, 1, 0]))
        }
        let known: [ImageAddress: ImageFile] = [.file("image.jpg"): try image(1), .file("image 2.jpg"): try image(2), .file("scan"): try image(1)]
        func free(_ name: String, _ width: UInt8) throws -> ImageAddress {
            EditorCore.freeAddress(.file(name), for: try image(width)) { known[$0] }
        }
        #expect(try free("image.jpg", 1) == .file("image.jpg"))
        #expect(try free("image.jpg", 2) == .file("image 2.jpg"))
        #expect(try free("image.jpg", 3) == .file("image 3.jpg"))
        #expect(try free("scan", 3) == .file("scan 2"))
        #expect(try free("new.jpg", 3) == .file("new.jpg"))
    }

    @Test("An emptied size gives the image its own size back")
    func emptySize() throws {
        let s = try session()
        try s.setImageSize(of: "photo", to: " ")
        #expect(try !s.exportVGL().contains("imageSize"))
    }

    @Test("Text that is no size is asked for again", arguments: ["wide", "0", "-3,4", "1,2,3", "300,"])
    func refusedSize(text: String) throws {
        let s = try session()
        let (step, conversation) = EditorCore.begin(.setImageSize, on: "photo", forcingChoice: false, in: s)
        #expect(step == .askText(prompt: ImageSize.prompt, initial: "200 × 100"))
        #expect(EditorCore.next(afterText: text, in: conversation).step == .perform(.setImageSize(node: "photo", to: text)))
        #expect(throws: VError.imageSizeRefused(text)) { try s.setImageSize(of: "photo", to: text) }
        #expect(
            EditorCore.next(afterRefusing: .imageSizeRefused(text), typed: text, in: conversation)
                == .askText(prompt: ImageSize.prompt, initial: text))
    }

    @Test("Choosing an image asks nothing: the browser's own dialog does")
    func choosingAsksNothing() throws {
        let step = EditorCore.begin(.chooseImage, on: "photo", forcingChoice: false, in: try session()).step
        #expect(step == .perform(.chooseImage(node: "photo")))
    }

    @Test("Given a file for an image, then an address with that name stays, and any other gives way to the name")
    func addressForAFile() {
        #expect(EditorCore.address(forFile: "a.jpg", replacing: .file("photos/a.jpg")) == "photos/a.jpg")
        #expect(EditorCore.address(forFile: "b.jpg", replacing: .file("photos/a.jpg")) == "b.jpg")
        #expect(EditorCore.address(forFile: "a.jpg", replacing: .web("https://example.com/a.jpg?w=9")) == "https://example.com/a.jpg?w=9")
        #expect(EditorCore.address(forFile: "a.jpg", replacing: nil) == "a.jpg")
        #expect(EditorCore.address(forFile: "a:b.jpg", replacing: nil) == "a-b.jpg", "a name that would not be read as a file")
    }

    @Test("What a document brought or its reader picked is its own, and comes before what the website gave")
    func imageKeys() {
        #expect(EditorCore.imageKeys(.file("a.jpg"), inDocument: "map") == ["map\na.jpg"])
        #expect(EditorCore.imageKeys(.web(Self.url), inDocument: "map") == ["map\n" + Self.url, Self.url])
    }

    @Test("A click on a missing image loads a web address once, and asks for the file otherwise")
    func missingImages() throws {
        let failed = ImageFailure(node: "photo", url: Self.url, reason: .notFound)
        let web = try session(" [image: \"\(Self.url)\"]")
        #expect(EditorCore.search(forImageOf: "photo", failed: [], in: web) == .load(Self.url))
        #expect(EditorCore.search(forImageOf: "photo", failed: [failed], in: web) == .chooseFile)
        #expect(EditorCore.search(forImageOf: "photo", failed: [], in: try session()) == .chooseFile)
        #expect(EditorCore.search(forImageOf: "photo", failed: [], in: try session("")) == .chooseFile)
    }

    private static let url = "https://example.com/a.jpg"

    @Test(
        "Given an address that gave no image, then the report names the node and says what to do",
        arguments: [
            (
                ImageFailure.Reason.notFound,
                #""KCBY": no image was found at https://example.com/a.jpg. Correct the address, or click the box to choose a file"#
            ),
            (
                .refused,
                #""KCBY": https://example.com/a.jpg may not be copied by other websites. Save the picture, then click the box to choose the file"#
            ),
        ])
    func failedAddress(reason: ImageFailure.Reason, message: String) throws {
        let s = try session(" [image: \"\(Self.url)\"]")
        let failure = ImageFailure(node: "photo", url: Self.url, reason: reason)
        let report = EditorCore.report(QualityReport(model: []), adding: [failure], in: s)
        #expect(report.warnings.contains(MessageWithSeverity(message: message, severity: .warning, target: .node("photo"))))
        #expect(!report.isClean)
    }

    @Test("Given an address that failed, when the image names another or is gone, then the warning goes too")
    func correctedAddress() throws {
        let s = try session(" [image: \"\(Self.url)\"]")
        let failure = ImageFailure(node: "photo", url: Self.url, reason: .notFound)
        func warnings() throws -> [String] {
            EditorCore.report(QualityReport(model: []), adding: [failure], in: s).warnings.map { $0.message }
        }
        #expect(try warnings().count == 1)
        try s.setImage(of: "photo", to: "https://example.com/b.jpg", size: nil)
        #expect(try warnings() == [])
        _ = try s.undo()
        #expect(try warnings().count == 1)
        try s.delete("photo")
        #expect(try warnings() == [])
    }

    @Test("Dragging the corner of an image resizes it, and shows the new outline meanwhile")
    func dragging() throws {
        let s = try session()
        let grabbed = EditorCore.grab(edgeEnd: nil, groupLabel: "", imageCorner: "photo", element: "photo", in: s)
        #expect(grabbed == .imageCorner("photo"))
        var state = GestureState()
        var effects: [GestureEffect] = []
        func send(_ event: GestureEvent) {
            let step = state.handling(
                event, holding: Selection(), in: s,
                hit: { Hit(element: "kc", moveDestination: "", overDiagram: true) }, anchor: { _ in .zero })
            state = step.state
            effects = step.effects
        }
        send(.press(at: .zero, button: 0, isPrimary: true, grab: grabbed, shift: false, alt: false, holdable: false))
        send(.move(to: VPoint(x: 40, y: 10), buttonsHeld: true, alt: false))
        #expect(effects.contains(.drawImageOutline("photo", by: VPoint(x: 40, y: 10))))
        send(.release(at: VPoint(x: 40, y: 10), alt: false, shift: false))
        #expect(
            effects.contains(.run(.resizeImage("photo", by: VPoint(x: 40, y: 10)), allowingBreak: false, at: VPoint(x: 40, y: 10))))
    }
}
