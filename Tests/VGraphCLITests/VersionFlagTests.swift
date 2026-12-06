import ArgumentParser
import Testing
import VGraph

@testable import vgraph_cli

@Suite("--version")
struct VersionFlagTests {
    @Test("Given --version, the CLI prints the engine version and nothing else")
    func printsEngineVersion() {
        do {
            _ = try VGraphCLI.parseAsRoot(["--version"])
            Issue.record("--version parsed as a command instead of printing the version")
        } catch {
            #expect(VGraphCLI.fullMessage(for: error) == EngineVersion.current)
            #expect(VGraphCLI.exitCode(for: error) == .success)
        }
    }
}
