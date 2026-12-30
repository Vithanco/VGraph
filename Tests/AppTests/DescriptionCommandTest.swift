import EditorCore
import Testing
import VGraph

@testable import App

@Suite("Describing a node")
struct DescriptionCommandTest {
    private func session() throws -> TestSession {
        try makeTestSession(
            vgl: """
                vgraph demo: C4 "Demo" {
                  group bank: SoftwareSystem "Bank" { node web: Container "Web"; }
                  node user: Person "Customer" [description: "Has an account"];
                  group plain "Plain" { node other: Person "Other"; }
                }
                """)
    }

    private func row(_ id: String, _ session: TestSession) -> MenuItem? {
        EditorCore.menu(for: id, in: session).first { $0.id == .setDescription }
    }

    @Test(
        "Given a node, when its description is written, then the document holds it, line breaks and quotes included",
        arguments: ["user", "bank"])
    func writes(id: String) throws {
        let s = try session()
        let text = "Pays \"by card\"\nand by phone"
        try s.setDescription(of: id, to: text)
        #expect(s.description(of: id) == text)
        try s.replaceDocument(vgl: try s.exportVGL())
        #expect(s.description(of: id) == text)
    }

    @Test("Given a described node, when the text is emptied, then the document names no description", arguments: ["", "  \n "])
    func clears(blank: String) throws {
        let s = try session()
        try s.setDescription(of: "user", to: blank)
        #expect(s.description(of: "user") == nil)
        #expect(try !s.exportVGL().contains("description"))
    }

    @Test("The menu says whether there is a description, and offers none where there can be none")
    func menuRow() throws {
        let s = try session()
        #expect(row("user", s)?.title == "Change description…")
        #expect(row("bank", s)?.title == "Add description…")
        #expect(row("bank", s)?.enabled == true)
        #expect(row("plain", s) == nil)
        #expect(throws: VError.commandUnavailable(.setDescription, target: "plain")) { try s.setDescription(of: "plain", to: "x") }
    }

    @Test("The field opens with the description there is, has room for several lines, and submitting it writes it")
    func asks() throws {
        let s = try session()
        let (step, conversation) = EditorCore.begin(.setDescription, on: "user", forcingChoice: false, in: s)
        #expect(step == .askText(prompt: "Description", initial: "Has an account", severalLines: true))
        #expect(
            EditorCore.next(afterText: "New", in: conversation).step == .perform(.setDescription(element: "user", to: "New")))
    }
}
