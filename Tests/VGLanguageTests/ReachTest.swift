import Testing
import VGraph

@testable import VGLanguage

@Suite("A reach on its own")
struct ReachTest {
    @Test(
        "It is written as in a view",
        arguments: [
            ("upstream all", Selector.Reach.upstream(.all)), ("downstream 2", .downstream(.steps(2))), ("+1", .around(.steps(1))),
            ("+all", .around(.all)),
        ])
    func accepted(_ text: String, _ reach: Selector.Reach) throws {
        #expect(try VGraphParser(logger: NoOpLogger()).reach(text) == reach)
    }

    @Test("Anything else is refused", arguments: ["", "upstream", "sideways 1", "upstream 1 2", "+"])
    func refused(_ text: String) {
        #expect(throws: VError.self) { try VGraphParser(logger: NoOpLogger()).reach(text) }
    }
}
