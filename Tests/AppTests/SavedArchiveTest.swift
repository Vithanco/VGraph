import EditorCore
import Foundation
import Testing
import VGraph

struct SavedArchiveTest {
    private static let image = ImageFile([UInt8](Data(base64Encoded: "R0lGODlhAwACAIAAAP8AAAAAACwAAAAAAwACAAACAoRRADs=")!))!
    private static let vgl = """
        vgraph m: IBIS, images { node a: Answer "A"; node p: Image "P" [image: "photos/a.gif"]; node q: Image "Q" [image: "b.gif"]; \
        node r: Image "R"; edge a -> p; edge a -> q; edge a -> r; }
        vview one "One" { exclude node p, q; }
        """

    @Test("Given a view that hides the images, when the document is saved with them, then they are all in the file")
    func savesWhatIsHidden() throws {
        let session = try makeTestSession(vgl: Self.vgl)
        try session.selectView("one")
        let saved = SavedArchive(vgl: Self.vgl, named: "trip", images: session.imageAddresses) { _ in Self.image }
        #expect(saved.name == "trip.vglz")
        #expect(saved.status == "Saved trip.vglz")
        let read = try DiagramArchive(saved.bytes)
        #expect(read.vgl == Self.vgl)
        #expect(read.image(at: .file("photos/a.gif")) != nil && read.image(at: .file("b.gif")) != nil)
    }

    @Test("Given an image the editor does not have, when the document is saved, then it says which one is not in the file")
    func namesMissing() throws {
        let saved = SavedArchive(vgl: Self.vgl, named: "trip", images: [.file("photos/a.gif"), .file("b.gif")]) {
            $0 == .file("b.gif") ? Self.image : nil
        }
        #expect(saved.status.hasPrefix("Saved trip.vglz without photos/a.gif:"))
        #expect(try DiagramArchive(saved.bytes).image(at: .file("b.gif")) != nil)
    }
}
