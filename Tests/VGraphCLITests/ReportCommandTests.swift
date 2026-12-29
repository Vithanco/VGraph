import Foundation
import Testing

@testable import vgraph_cli

@Suite("report")
struct ReportCommandTests {
    /// The files written beside `out.md`, by name.
    private func report(_ name: String?, _ vgl: String, _ options: [String] = []) throws -> [String: String] {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let input = folder.appendingPathComponent("in.vgl")
        try vgl.write(to: input, atomically: true, encoding: .utf8)
        var command = try VGraphCLI.parseAsRoot(
            ["report"] + (name.map { [$0] } ?? []) + ["--input", input.path, "--output", folder.appendingPathComponent("out.md").path] + options)
        try command.run()
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0 != "in.vgl" }
        return try Dictionary(
            uniqueKeysWithValues: names.map { ($0, try String(contentsOf: folder.appendingPathComponent($0), encoding: .utf8)) })
    }

    @Test("It writes the Markdown report")
    func review() throws {
        let files = try report("review", #"vgraph t: CRT "T" { node a: Changeable "A" [clarity: (open "Which A?")]; }"#)
        #expect(files.keys.sorted() == ["out-1.svg", "out.md"])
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

    @Test("Types and reach choose what the report is about")
    func parameters() throws {
        let vgl = #"vgraph t: CRT "T" { node a: Changeable "A"; node b: UndesirableEffect "B"; node c: Given "C"; edge a -> b; }"#
        let both = try report("overview", vgl, ["--type", "Changeable", "--type", "UndesirableEffect"])
        #expect(both["out.md"]?.contains("| A |") == true && both["out.md"]?.contains("| C |") == false)
        let details = try report("details", vgl, ["--type", "Changeable", "--reach", "downstream 1"])
        #expect(details["out.md"]?.contains("| B |") == true)
        #expect(details.keys.sorted() == ["out-1.svg", "out.md"])
    }

    @Test("Without a name it writes the standard report")
    func unnamed() throws {
        let vgl = #"vgraph t: BBS "T" { node b: Benefit "B"; node c: BusinessChange "C"; edge c -> b; }"#
        let files = try report(nil, vgl)
        #expect(files == (try report("standard", vgl)))
        #expect(files.keys.sorted() == ["out-1.svg", "out-2.svg", "out.md"])
    }

    @Test("Its help says which notations have a standard report, and which reports take a type")
    func help() {
        let help = VGraphCLI.helpMessage(for: WriteReport.self, columns: 1000)
        #expect(help.contains("BBS (Benefit)"))
        #expect(help.contains("for standard, overview, details;"))
    }

    @Test("It fails for a report that does not suit the diagram, or does not exist", arguments: ["review", "nope"])
    func refusals(_ name: String) {
        #expect(throws: (any Error).self) { try report(name, #"vgraph t: IBIS "T" { }"#) }
    }
}
