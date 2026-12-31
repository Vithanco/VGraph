import Foundation
import TestSupport
import Testing
import VGraph

@testable import vgraph_cli

@Suite("Images beside a document")
struct ImageFolderTests {
    private static let gif = Data(base64Encoded: "R0lGODlhAwACAIAAAP8AAAAAACwAAAAAAwACAAACAoRRADs=")!

    /// `outside.gif` and `maps2/near.gif` lie beside the folder of the document, not in it.
    private func inFolder<Result>(_ body: (URL) throws -> Result) throws -> Result {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let maps = root.appendingPathComponent("maps")
        try FileManager.default.createDirectory(at: maps.appendingPathComponent("photos"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("maps2"), withIntermediateDirectories: true)
        try Self.gif.write(to: maps.appendingPathComponent("photos/a b.gif"))
        try Self.gif.write(to: root.appendingPathComponent("outside.gif"))
        try Self.gif.write(to: root.appendingPathComponent("maps2/near.gif"))
        try Data("secret".utf8).write(to: maps.appendingPathComponent("text.jpg"))
        try FileManager.default.createSymbolicLink(
            at: maps.appendingPathComponent("link.gif"), withDestinationURL: root.appendingPathComponent("outside.gif"))
        try FileManager.default.createSymbolicLink(
            at: maps.appendingPathComponent("next"), withDestinationURL: root.appendingPathComponent("maps2"))
        return try body(maps)
    }

    @Test("Given a document, when it names an image below its folder, then that is found, with either slash")
    func findsBelow() throws {
        try inFolder { maps in
            let images = ImageFolder(of: maps.appendingPathComponent("map.vgl").path)
            #expect(images.image(at: .file("photos/a b.gif"))?.size == VSize(width: 3, height: 2))
            #expect(images.image(at: .file("photos\\a b.gif")) != nil)
        }
    }

    @Test("Given an image that is elsewhere, on the web, missing or no image, then it is not loaded, and a warning says why")
    func refusesTheRest() throws {
        try inFolder { maps in
            for (address, reason) in [
                (ImageAddress.file("../outside.gif"), "leads out"), (.file("link.gif"), "leads out"), (.file("next/near.gif"), "leads out"),
                (.file("../maps2/near.gif"), "leads out"), (.file("gone.gif"), "was not found"), (.file("photos"), "is not a JPEG"),
                (.file("text.jpg"), "is not a JPEG"), (.web("https://example.com/a.gif"), "is not loaded"),
            ] {
                let log = LogCapture()
                let logger = PrintLogger(environment: [:], sink: log.write)
                #expect(ImageFolder(of: maps.appendingPathComponent("map.vgl").path, logger: logger).image(at: address) == nil)
                #expect(log.lines.count == 1 && log.text.contains(reason), "\(address): \(log.lines)")
            }
        }
    }

    @Test("Given an image that several pictures of a report show, then a warning about it comes once")
    func warnsOnce() throws {
        try inFolder { maps in
            let log = LogCapture()
            let images = ImageFolder(of: maps.appendingPathComponent("map.vgl").path, logger: PrintLogger(environment: [:], sink: log.write))
            #expect(images.image(at: .file("gone.gif")) == nil)
            #expect(images.image(at: .file("gone.gif")) == nil)
            #expect(log.lines.count == 1)
        }
    }

    @Test("Given a document with an image, when svg runs on it, then the image is in the drawing")
    func rendersIt() throws {
        try inFolder { maps in
            let document = maps.appendingPathComponent("map.vgl")
            let vgl = #"vgraph m: IBIS, images { node a: Answer "A"; node p: Image "P" [image: "photos/a b.gif"]; edge a -> p; }"#
            try vgl.write(to: document, atomically: true, encoding: .utf8)
            let output = maps.appendingPathComponent("map.svg")
            try Svg.parse(["--input", document.path, "--output", output.path]).run()
            #expect(try String(contentsOf: output, encoding: .utf8).contains("href=\"data:image/gif;base64,\(Self.gif.base64EncodedString())\""))
        }
    }

    @Test("Given a document and its image, when they are packed and moved elsewhere, then the archive draws what the folder drew")
    func packsAndReads() throws {
        try inFolder { maps in
            let document = maps.appendingPathComponent("map.vgl")
            let web = ImageAddress("https://example.com/b.gif")!
            let vgl = """
                vgraph m: IBIS, images { node a: Answer "A"; node p: Image "P" [image: "photos\\\\a b.gif"]; \
                node w: Image "W" [image: "\(web.written)"]; node g: Image "G" [image: "gone.gif"]; edge a -> p; edge a -> w; edge a -> g; }
                """
            try vgl.write(to: document, atomically: true, encoding: .utf8)
            // As it is after unpacking an archive the editor made.
            let copy = maps.appendingPathComponent(web.pathBesideDocument)
            try FileManager.default.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Self.gif.write(to: copy)

            let packed = maps.deletingLastPathComponent().appendingPathComponent("moved.vglz")
            try Vgl.parse(["--input", document.path, "--output", packed.path]).run()
            let drawings = try [document, packed].map { source in
                let output = source.appendingPathExtension("svg")
                try Svg.parse(["--input", source.path, "--output", output.path]).run()
                return try String(contentsOf: output, encoding: .utf8)
            }
            #expect(drawings[0].components(separatedBy: "href=\"data:image/gif").count == 3)
            // The text a drawing carries is the author's own, which packing writes afresh.
            let pictures = drawings.map { $0.components(separatedBy: "</metadata>").last }
            #expect(pictures[0] == pictures[1])
        }
    }

    @Test("Given an archive without an image the document names, then a warning names it")
    func warnsAboutArchive() throws {
        let archive = try DiagramArchive(DiagramArchive.bytes(vgl: "", named: "m", images: [:]))
        let log = LogCapture()
        #expect(ImageFolder(in: archive, logger: PrintLogger(environment: [:], sink: log.write)).image(at: .file("gone.gif")) == nil)
        #expect(log.lines.count == 1 && log.text.contains("gone.gif is not in the archive"))
    }

    @Test("Given a damaged archive, then the command fails instead of drawing something")
    func refusesDamaged() throws {
        try inFolder { maps in
            let broken = maps.appendingPathComponent("map.vglz")
            try Data("PK\u{3}\u{4} no more".utf8).write(to: broken)
            #expect(throws: (any Error).self) { try Svg.parse(["--input", broken.path]).run() }
        }
    }
}
