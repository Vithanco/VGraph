import Foundation
import TestSupport
import Testing

@testable import App

@Suite("A host gets a report as JSON")
struct ReportJSONTests {
    private struct Written: Decodable {
        struct Picture: Decodable {
            let name: String
            let svg: String
        }
        let text: String
        let pictures: [Picture]
    }

    @Test("The text names the pictures that come with it")
    func findings() throws {
        let json = try VGraphTestApp().reportWrappedInJSON(
            "findings", of: "vgraph t: IBIS \"A \\\"quoted\\\" title\" { node a: Question \"Q\"; }", pictures: "plan")
        let written = try JSONDecoder().decode(Written.self, from: Data(json.utf8))
        #expect(written.text.hasPrefix("# Findings: A \"quoted\" title\n"))
        #expect(written.pictures.first?.name == "plan-1.svg")
        #expect(written.pictures.allSatisfy { $0.svg.hasPrefix("<svg ") && written.text.contains("](<\($0.name)>)") })
    }

    @Test("A host that names no pictures gets the text alone")
    func textOnly() throws {
        let json = try VGraphTestApp().reportWrappedInJSON("findings", of: "vgraph t: IBIS \"T\" { node a: Question \"Q\"; }", pictures: nil)
        let written = try JSONDecoder().decode(Written.self, from: Data(json.utf8))
        #expect(written.pictures.isEmpty)
        #expect(written.text.contains("## Warnings") && !written.text.contains("!["))
    }
}
