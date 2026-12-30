import Foundation
import Testing

@testable import App

@Suite("A host decomposes a node without a session")
struct DecomposeForAHostTests {
    private func decomposed(bankLabel: String) throws -> String {
        let json = try makeTestApp().decomposeWrappedInJSON(
            """
            vgraph g: C4 "G" {
              node alice: Person "Alice";
              node bank: SoftwareSystem "\(bankLabel)";
              edge alice -> bank "logs in";
            }
            """, node: "bank")
        return try #require(try JSONDecoder().decode([String: String].self, from: Data(json.utf8))["vgl"])
    }

    @Test("Given a node whose type has a detailing, when decomposed, then the JSON holds the updated document")
    func returnsTheUpdatedDocument() throws {
        let vgl = try decomposed(bankLabel: "Bank")

        #expect(vgl.contains("group bank: SoftwareSystem \"Bank\""), "\(vgl)")
        #expect(vgl.contains(": Container \"Change Me\""), "\(vgl)")
    }

    @Test(
        "Given text JSON cannot hold as it is, when decomposed, then a host still reads it back unchanged",
        arguments: ["a\tb", "a\u{0B}b", "a\u{1F}b", "a\r\nb", "Bänk 🏦"])
    func survivesJSON(label: String) throws {
        let vgl = try decomposed(bankLabel: label)

        #expect(vgl.contains("SoftwareSystem \"\(label)\""), "\(vgl.debugDescription)")
    }
}
