import Foundation
import Testing

@testable import VGraph

/// `zip -r` on a folder with `m.vgl`, `photos/dot.gif` and `web/ec9788d2-b.gif`: compressed, unlike what VGraph writes.
private let zipped = [UInt8](
    Data(
        base64Encoded:
            "UEsDBBQAAgAIAHe3nl2cD4xd9wAAALAEAAAFAAAAbS52Z2xtkjtuAkEQBXNO0SImmO6eLxnOiH0CJFbYAWsLJAgs390OCObp9SQbdElPW6rH5Xb6/pDrXo5vx/edfF5Pl+UuPxv5f+vXeZE17eWw3p/LTbavb9pOZ6VzL3UGjICWfAacgFJgIhPgo81AIcBynoFKwND53vieYaHzTwxYGATUDBPKHnPvQLBK9wIEu9RuQLBMGwCwzN5xhG02xxHWWRqusNBsUIWyUWuQhbJSNejCWOlo2F5Qp8GKsdLacCXoUyEOCwKtUIcFhSrkYYFTqMOCRhVHgkgrjgSVJljxoNICeXhQaYI8PKg0Qx7OSjUlnJmdyuv9bv4AUEsDBAoAAAAAAHe3nl0AAAAAAAAAAAAAAAAEAAAAd2ViL1BLAwQUAAIACAB3t55dyXZ5dh4AAAAjAAAAEgAAAHdlYi9lYzk3ODhkMi1iLmdpZnP3dLOwTGRmYGJoYGD4zwACOiACJMLAxNQSyGANAFBLAwQKAAAAAAB3t55dAAAAAAAAAAAAAAAABwAAAHBob3Rvcy9QSwMEFAACAAgAd7eeXcl2eXYeAAAAIwAAAA4AAABwaG90b3MvZG90LmdpZnP3dLOwTGRmYGJoYGD4zwACOiACJMLAxNQSyGANAFBLAQIeAxQAAgAIAHe3nl2cD4xd9wAAALAEAAAFAAAAAAAAAAEAAACkgQAAAABtLnZnbFBLAQIeAwoAAAAAAHe3nl0AAAAAAAAAAAAAAAAEAAAAAAAAAAAAEADtQRoBAAB3ZWIvUEsBAh4DFAACAAgAd7eeXcl2eXYeAAAAIwAAABIAAAAAAAAAAAAAAKSBPAEAAHdlYi9lYzk3ODhkMi1iLmdpZlBLAQIeAwoAAAAAAHe3nl0AAAAAAAAAAAAAAAAHAAAAAAAAAAAAEADtQYoBAABwaG90b3MvUEsBAh4DFAACAAgAd7eeXcl2eXYeAAAAIwAAAA4AAAAAAAAAAAAAAKSBrwEAAHBob3Rvcy9kb3QuZ2lmUEsFBgAAAAAFAAUAFgEAAPkBAAAAAA=="
    )!)

@Suite("A diagram and its images in one file")
struct DiagramArchiveTests {
    private static let gif = [UInt8](Data(base64Encoded: "R0lGODlhAwACAIAAAP8AAAAAACwAAAAAAwACAAACAoRRADs=")!)
    private static let image = ImageFile(gif)!
    private static let web = ImageAddress("https://pictures.example/a/b.gif?size=2")!

    private func refusal(_ bytes: [UInt8]) -> VError? {
        do throws(VError) {
            _ = try DiagramArchive(bytes)
            return nil
        } catch { return error }
    }

    @Test("What is saved is read back: the text as it was, images in folders, and those from the web")
    func roundTrip() throws {
        let vgl = "vgraph m: IBIS, images {} // é 日本"
        let kept: [ImageAddress: ImageFile] = [.file("Linked Files\\KC 1.gif"): Self.image, .file("a.gif"): Self.image, Self.web: Self.image]
        let bytes = DiagramArchive.bytes(vgl: vgl, named: "trip/2026", images: kept)
        #expect(DiagramArchive.isArchive(bytes))
        let read = try DiagramArchive(bytes)
        #expect(read.vgl == vgl)
        for address in kept.keys { #expect(read.image(at: address) == Self.image, "\(address)") }
        #expect(read.image(at: .file("Linked Files/KC 1.gif")) == Self.image)
        #expect(read.image(at: .file("b.gif")) == nil)
        #expect(read.image(at: ImageAddress("https://pictures.example/a/b.gif?size=3")!) == nil)
    }

    @Test("A folder that something else compressed is read")
    func readsCompressed() throws {
        let read = try DiagramArchive(zipped)
        #expect(read.vgl.hasPrefix("vgraph m: IBIS, images"))
        #expect(read.vgl.utf8.count == 1200)
        #expect(read.image(at: .file("photos/dot.gif")) == Self.image)
        #expect(read.image(at: .file("./photos/dot.gif")) == Self.image)
        #expect(read.image(at: Self.web) == Self.image)
    }

    @Test("Of several VGL files the outermost is the diagram; images are found from there")
    func outermost() throws {
        let read = try DiagramArchive(
            ZipFile.bytes([
                ("map/old/m.vgl", Array("old".utf8)), ("map/m.vgl", Array("new".utf8)), ("__MACOSX/._m.vgl", [0]),
                ("map/a.gif", Self.gif), ("b.gif", Self.gif),
            ]))
        #expect(read.vgl == "new")
        #expect(read.image(at: .file("a.gif")) != nil)
        #expect(read.image(at: .file("b.gif")) == nil)
    }

    @Test("An archive without one diagram says what is wrong")
    func refusals() {
        #expect(refusal(ZipFile.bytes([("a.gif", Self.gif)])) == .archiveRefused(.noDiagram))
        #expect(refusal(ZipFile.bytes([])) == .archiveRefused(.noDiagram))
        #expect(refusal(ZipFile.bytes([("a.vgl", []), ("b.vgl", [])])) == .archiveRefused(.severalDiagrams))
        #expect(refusal(Array("PK\u{3}\u{4} and no more".utf8)) == .archiveRefused(.damaged))
        #expect(!DiagramArchive.isArchive(Array("vgraph m: IBIS {}".utf8)))
    }

    @Test("A small file cannot unpack into more than the limit")
    func tooLarge() {
        var bytes = zipped
        let size = bytes.indices.last { bytes[$0...].starts(with: [0x50, 0x4B, 1, 2]) }! + 24
        bytes.replaceSubrange(size..<(size + 4), with: [0, 0, 0, 0x7F])
        #expect(refusal(bytes) == .archiveRefused(.tooLarge))
    }

    @Test("A file cut short or changed anywhere is refused or read in part, and never crashes")
    func damaged() {
        for length in stride(from: 0, to: zipped.count - 1, by: 3) { #expect(refusal(Array(zipped[..<length])) != nil) }
        for at in zipped.indices {
            for flip in [UInt8(0xFF), 1] {
                var bytes = zipped
                bytes[at] ^= flip
                guard let read = try? DiagramArchive(bytes) else { continue }
                #expect(read.vgl.utf8.count == 1200)
                let image = read.image(at: .file("photos/dot.gif"))
                #expect(image == nil || image == Self.image)
            }
        }
    }
}
