import Testing
import VGraph

@testable import App

struct WriteReportTest {
    let report = Report(
        title: "R", blocks: [.paragraph([.plain("text")]), .figure(Report.Figure(caption: "c", graph: VGraph()))])

    @Test func textAloneNeedsNoLayoutEngine() throws {
        let written = try makeTestApp().write(report)
        #expect(written.text == "# R\n\ntext\n")
        #expect(written.pictures.isEmpty)
    }

    @Test func aFigureThatCannotBeDrawnFailsTheReport() {
        #expect(throws: VError.self) { try makeTestApp().write(report) { "\($0).svg" } }
    }
}
