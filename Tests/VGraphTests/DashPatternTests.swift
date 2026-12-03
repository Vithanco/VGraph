import Testing

@testable import VGraph

@Suite("Dash pattern")
struct DashPatternTests {

    @Test("Given VGL's spelling, when read, then the lengths come back as numbers")
    func readsLengths() throws {
        #expect(try DashPattern.fromString("8,4") == DashPattern([8, 4]))
        #expect(try DashPattern.fromString("2 5") == DashPattern([2, 5]))
        #expect(try DashPattern.fromString("2.5, 1") == DashPattern([2.5, 1]))
        #expect(try DashPattern.fromString("") == .solid)
    }

    @Test("Given lengths, when written, then they read back as VGL writes them")
    func writesVGLSpelling() {
        #expect(DashPattern([8, 4]).asString == "8,4")
        #expect(DashPattern([2.5, 1]).asString == "2.5,1")
        #expect(DashPattern.solid.asString == "")
    }

    @Test(
        "Given something that is not non-negative finite lengths, when read, then it is refused",
        arguments: ["foo", "4,-2", "4,x", "inf", "4,infinity", "1e400"])
    func refusesNonLengths(_ text: String) {
        #expect(throws: VError.self) { try DashPattern.fromString(text) }
    }
}
