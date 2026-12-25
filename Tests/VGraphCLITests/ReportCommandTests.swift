import Foundation
import Testing

@testable import vgraph_cli

@Suite("report")
struct ReportCommandTests {
    /// The files written beside `out.md`, by name.
    private func report(_ name: String, _ vgl: String) throws -> [String: String] {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let input = folder.appendingPathComponent("in.vgl")
        try vgl.write(to: input, atomically: true, encoding: .utf8)
        var command = try VGraphCLI.parseAsRoot(
            ["report", name, "--input", input.path, "--output", folder.appendingPathComponent("out.md").path])
        try command.run()
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0 != "in.vgl" }
        return try Dictionary(
            uniqueKeysWithValues: names.map { ($0, try String(contentsOf: folder.appendingPathComponent($0), encoding: .utf8)) })
    }

    @Test("It writes the Markdown report")
    func review() throws {
        let files = try report("review", #"vgraph t: CRT "T" { node a: Changeable "A" [clarity: (open "Which A?")]; }"#)
        #expect(files.keys.sorted() == ["out.md"])
        #expect(files["out.md"]?.contains("  - open: Which A?") == true)
    }

    @Test("It saves the pictures beside the report, under the names the text uses")
    func pictures() throws {
        let files = try report("findings", #"vgraph t: IBIS "T" { node a: Question "First"; node b: Question "Second"; }"#)
        let markdown = try #require(files["out.md"])
        #expect(files.count > 1)
        for (name, content) in files where name != "out.md" {
            #expect(name.hasPrefix("out-") && name.hasSuffix(".svg") && content.hasPrefix("<svg "))
            #expect(markdown.contains("](<\(name)>)"))
        }
    }

    @Test("It fails for a report that does not suit the diagram, or does not exist", arguments: ["review", "nope"])
    func refusals(_ name: String) {
        #expect(throws: (any Error).self) { try report(name, #"vgraph t: IBIS "T" { }"#) }
    }
}
