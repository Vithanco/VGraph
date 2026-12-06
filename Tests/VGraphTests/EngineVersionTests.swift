import Testing
import VGraph

@Suite("Engine version")
struct EngineVersionTests {
    @Test("Given any build, the engine version is a release number or the next patch marked -dev")
    func releaseOrDev() {
        let parts = EngineVersion.current.split(separator: "-", omittingEmptySubsequences: false)
        #expect(parts.count == 1 || (parts.count == 2 && parts[1] == "dev"))
        let numbers = parts[0].split(separator: ".", omittingEmptySubsequences: false)
        #expect(numbers.count == 3)
        #expect(numbers.allSatisfy { !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } })
    }
}
