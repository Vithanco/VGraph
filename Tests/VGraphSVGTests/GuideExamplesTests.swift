import Foundation
import Testing

@testable import App
@testable import TestSupport
@testable import VGraph

/// The guide's examples are VGL held in Markdown, so nothing else notices one going
/// stale. A ```` ```vgl ```` block with a `vgraph` or `metagraph` line is a whole
/// document, and a reader copies it into the editor expecting no complaints.
/// `vgl shows-problem` marks one that is meant to be flagged; `vgl fragment` one
/// that only sketches syntax.
@Suite("The VGL guide's examples")
struct GuideExamplesTests {
    struct Example: Sendable, CustomTestStringConvertible {
        let line: Int
        let flags: [String]
        let vgl: String

        var testDescription: String { "VGL_GUIDE.md:\(line)" }

        var isDocument: Bool {
            !flags.contains("fragment")
                && vgl.split(separator: "\n").contains { line in
                    let words = line.split(separator: " ")
                    return words.first == "vgraph" || words.first == "metagraph"
                }
        }

        var showsProblem: Bool { flags.contains("shows-problem") }
    }

    static let knownFlags: Set<String> = ["fragment", "shows-problem"]

    static let examples: [Example] = {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let guide = (try? String(contentsOf: repo.appendingPathComponent("docs/VGL_GUIDE.md"), encoding: .utf8)) ?? ""
        return vglBlocks(in: guide)
    }()

    static let cleanDocuments = examples.filter { $0.isDocument && !$0.showsProblem }

    static func vglBlocks(in markdown: String) -> [Example] {
        var blocks: [Example] = []
        var open: (line: Int, info: [String], body: [String])?
        for (index, line) in markdown.components(separatedBy: "\n").enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let block = open {
                if trimmed == "```" {
                    if block.info.first == "vgl" {
                        blocks.append(
                            Example(line: block.line, flags: Array(block.info.dropFirst()), vgl: block.body.joined(separator: "\n")))
                    }
                    open = nil
                } else {
                    open?.body.append(line)
                }
            } else if trimmed.hasPrefix("```") {
                open = (index + 1, trimmed.dropFirst(3).split(separator: " ").map(String.init), [])
            }
        }
        return blocks
    }

    private let app = VGraphTestApp()

    @Test("Given the guide, then it has whole documents and marks examples only with known flags")
    func theGuideHasDocuments() {
        #expect(!Self.cleanDocuments.isEmpty)
        let unknown = Self.examples.filter { !Set($0.flags).isSubset(of: Self.knownFlags) }
        #expect(unknown.isEmpty, "unknown flags at \(unknown.map { "\($0.testDescription) \($0.flags)" })")
    }

    @Test("Given a whole document in the guide, when rendered, then its quality report is clean", arguments: cleanDocuments)
    func documentIsClean(example: Example) throws {
        let report = try app.renderGraph(example.vgl).qualityReport
        #expect(report.isClean, "\(report.messages.filter { $0.severity != .info }.map { $0.message })")
    }

    @Test("Given an example marked shows-problem, when rendered, then it is flagged")
    func markedExampleIsFlagged() throws {
        for example in Self.examples where example.showsProblem {
            #expect(example.isDocument, "\(example.testDescription) is marked shows-problem but is not a whole document")
            #expect(!(try app.renderGraph(example.vgl).qualityReport.isClean), "\(example.testDescription) is no longer flagged")
        }
    }
}
