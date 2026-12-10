import TestSupport
import Testing
import VGraph

@testable import vgraph_cli

@Suite("CLI log level")
struct CLILoggerTests {
    @Test("Given no VGRAPH_LOG_LEVEL, when the CLI app is built, then its logger is at warn")
    func defaultIsWarn() {
        #expect(PrintLogger(environment: [:]).level == .warn)
    }

    @Test("Given a warning while an SVG is printed, then it goes to stderr and leaves the SVG whole")
    func warningsStayOutOfTheOutput() async throws {
        let result = try #require(
            await #expect(
                processExitsWith: .success, observing: [\.standardOutputContent, \.standardErrorContent]
            ) {
                PrintLogger(environment: [:]).warn("careful")
            })
        #expect(!String(decoding: result.standardOutputContent, as: UTF8.self).contains("careful"))
        #expect(String(decoding: result.standardErrorContent, as: UTF8.self).contains("WARN: careful"))
    }
}
