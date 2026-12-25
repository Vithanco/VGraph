import Foundation
import Testing

@testable import vgraph_cli

@Suite("review")
struct ReviewCommandTests {
    private func review(_ vgl: String) throws -> String {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let input = folder.appendingPathComponent("in.vgl")
        let output = folder.appendingPathComponent("out.md")
        try vgl.write(to: input, atomically: true, encoding: .utf8)
        var command = try VGraphCLI.parseAsRoot(["review", "--input", input.path, "--output", output.path])
        try command.run()
        return try String(contentsOf: output, encoding: .utf8)
    }

    @Test("It writes the Markdown report")
    func report() throws {
        let markdown = try review(#"vgraph t: CRT "T" { node a: Changeable "A" [clarity: (open "Which A?")]; }"#)
        #expect(markdown.hasPrefix("# Review: T\n"))
        #expect(markdown.contains("  - open: Which A?"))
    }

    @Test("It fails in a notation that cannot be reviewed yet")
    func otherNotation() {
        #expect(throws: (any Error).self) { try review(#"vgraph t: IBIS "T" { }"#) }
    }
}
