import Foundation
import Testing

@testable import VGraph

@Suite("Image files")
struct ImageFileTests {

    /// Each 3 wide and 2 high, written by other programs.
    private static let png =
        "iVBORw0KGgoAAAANSUhEUgAAAAMAAAACCAIAAAASFvFNAAAAEElEQVR4nGP4z8AARAwQCgAf7gP9i18U1AAAAABJRU5ErkJggg=="
    private static let gif = "R0lGODlhAwACAIAAAP8AAAAAACwAAAAAAwACAAACAoRRADs="

    private func bytes(_ base64: String) -> [UInt8] { [UInt8](Data(base64Encoded: base64)!) }
    private func ascii(_ text: String) -> [UInt8] { Array(text.utf8) }

    private func jpeg(orientation: UInt8? = nil) -> [UInt8] {
        let exif: [UInt8] =
            orientation.map {
                let tiff: [UInt8] = [0x4D, 0x4D, 0, 42, 0, 0, 0, 8, 0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, $0, 0, 0, 0, 0, 0, 0]
                return [0xFF, 0xE1, 0, UInt8(tiff.count + 8)] + ascii("Exif") + [0, 0] + tiff
            } ?? []
        let table: [UInt8] = [0xFF, 0xC4, 0, 4, 9, 9]
        return [0xFF, 0xD8] + exif + table + [0xFF, 0xC0, 0, 11, 8, 0, 2, 0, 3, 1, 1, 0x11, 0, 0xFF, 0xD9]
    }

    private func webp(_ chunk: String, _ payload: [UInt8]) -> [UInt8] {
        ascii("RIFF") + [0, 0, 0, 0] + ascii("WEBP") + ascii(chunk) + [UInt8(payload.count), 0, 0, 0] + payload
    }

    private func size(_ bytes: [UInt8]) -> VSize? { ImageFile(bytes)?.size }

    @Test("Given an image of 3 by 2 in each format, when read, then its type and size come from its bytes")
    func readsEachFormat() {
        let files: [(String, [UInt8])] = [
            ("image/png", bytes(Self.png)), ("image/gif", bytes(Self.gif)), ("image/jpeg", jpeg()),
            ("image/webp", webp("VP8X", [0, 0, 0, 0, 2, 0, 0, 1, 0, 0])),
            ("image/webp", webp("VP8L", [0x2F, 0x02, 0x40, 0, 0, 0, 0, 0, 0, 0])),
            ("image/webp", webp("VP8 ", [0, 0, 0, 0x9D, 0x01, 0x2A, 3, 0, 2, 0])),
            ("image/svg+xml", ascii(#"<?xml version="1.0"?><!-- a <b> --><svg xmlns="x" width="3px" height='2'/>"#)),
        ]
        for (type, bytes) in files {
            let file = ImageFile(bytes)
            #expect(file?.type == type)
            #expect(file?.size == VSize(width: 3, height: 2), "\(type)")
        }
    }

    @Test("Given a phone photo stored on its side, when read, then width and height are as it is seen")
    func followsTheOrientation() {
        #expect(size(jpeg(orientation: 1)) == VSize(width: 3, height: 2))
        #expect(size(jpeg(orientation: 6)) == VSize(width: 2, height: 3))
    }

    @Test("Given an SVG without a width in pixels, when read, then its viewBox says how large it is, and without one it has no size")
    func sizesAnSVG() {
        #expect(size(ascii(#"<svg width="100%" viewBox="0 0 30 20">"#)) == VSize(width: 30, height: 20))
        #expect(size(ascii(#"<svg stroke-width="7" viewBox="0,0,30,20">"#)) == VSize(width: 30, height: 20))
        #expect(ImageFile(ascii("<svg>")) != nil)
        #expect(size(ascii("<svg>")) == nil)
    }

    @Test("Given bytes that are no image, or stop too early, when read, then there is no image")
    func refusesTheRest() {
        let heic: [UInt8] = [0, 0, 0, 24] + ascii("ftypheic") + [UInt8](repeating: 0, count: 40)
        for other in [[], ascii("%PDF-1.4"), heic, ascii("<html><svg></svg></html>"), ascii("root:x:0:0")] {
            #expect(ImageFile(other) == nil)
        }
        for whole in [bytes(Self.png), jpeg(orientation: 6), webp("VP8X", [0, 0, 0, 0, 2, 0, 0, 1, 0, 0])] {
            for length in 0..<whole.count { _ = ImageFile(Array(whole.prefix(length))) }
            #expect(ImageFile(Array(whole.prefix(12))) == nil)
        }
    }

    @Test("Given bytes of any length, when made into a data address, then a decoder gives the same bytes back")
    func encodes() throws {
        for extra in 0...3 {
            let original = bytes(Self.gif) + [UInt8](repeating: 0xFB, count: extra)
            let address = try #require(ImageFile(original)).dataAddress
            #expect(address.hasPrefix("data:image/gif;base64,"))
            #expect(Data(base64Encoded: String(address.dropFirst(22))) == Data(original))
        }
    }

    @Test("Given a JPEG padded between its parts, as the format allows, when read, then it still has its size")
    func readsPaddedPhotos() {
        let photo = jpeg(orientation: 1)
        #expect(size(photo.prefix(2) + [0xFF, 0xFF, 0xFF] + photo.dropFirst(2)) == VSize(width: 3, height: 2))
    }

    @Test("Given a data address, when read, then it is the image it was made from")
    func readsDataAddresses() throws {
        for extra in 0...3 {
            let image = try #require(ImageFile(bytes(Self.gif) + [UInt8](repeating: 0xFB, count: extra)))
            #expect(ImageFile(dataAddress: image.dataAddress) == image)
        }
    }

    @Test(
        "Given a data address that holds no image, when read, then there is none",
        arguments: [
            "", "data:image/gif;base64,", "data:image/gif;base64,R0lG", "data:image/gif;base64,!!!!", "data:image/png,plain",
            "https://example.com/a.gif", "data:image/png;base64," + Data("<html></html>".utf8).base64EncodedString(),
        ])
    func refusesDataAddresses(_ address: String) {
        #expect(ImageFile(dataAddress: address) == nil)
    }

    @Test("Given an image and one side dragged, when resized, then the proportions stay")
    func keepsProportions() {
        let size = VSize(width: 200, height: 100)
        #expect(size.resized(byDraggingCorner: VPoint(x: 100, y: 0)) == VSize(width: 300, height: 150))
        #expect(size.resized(byDraggingCorner: VPoint(x: 0, y: -50)) == VSize(width: 100, height: 50))
        #expect(size.resized(byDraggingCorner: VPoint(x: -500, y: -500)) == VSize(width: 32, height: 16))
    }
}
