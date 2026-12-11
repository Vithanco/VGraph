import Testing
import VGraph

private func source(view rules: String) -> String {
    """
    vgraph demo: IBIS "Demo" {
      node q: Question "Which way?";
      node a: Answer "Turn left";
      node lonely: Question "Anyone?";
      group g "Options" {
        node b: Answer "Turn right";
      }
      edge q -> a;
      edge q -> b;
    }
    vview v {
      \(rules)
    }
    """
}

struct ViewFindingsTest {
    @Test func aViewNamingANodeThatDoesNotExistIsAViewFinding() throws {
        let report = try renderedReport(source(view: "include node q, nosuchnode;"), view: "v")
        #expect(report.view.map { $0.message } == [#"View "v" names "nosuchnode", but there is no such node"#])
        #expect(report.view.map { $0.severity } == [.warning])
    }

    @Test func aViewNamingAGroupThatDoesNotExistIsAViewFinding() throws {
        let report = try renderedReport(source(view: "include group g, nosuchgroup;"), view: "v")
        #expect(report.view.map { $0.message } == [#"View "v" names "nosuchgroup", but there is no such group"#])
    }

    @Test func aNameIsReportedOnceHoweverOftenTheViewUsesIt() throws {
        let report = try renderedReport(
            source(view: "include node q, nosuchnode;\n  exclude node nosuchnode downstream 1;"), view: "v")
        #expect(report.view.count == 1)
    }

    @Test func theModelHasNoViewFindings() throws {
        #expect(try renderedReport(source(view: "include node nosuchnode;")).view.isEmpty)
    }

    @Test func whatTheChecksSayAboutTheModelStaysInTheModelPart() throws {
        let report = try renderedReport(source(view: "include node q, nosuchnode;"), view: "v")
        #expect(report.model.contains { $0.message.contains("Anyone?") })
        #expect(!report.view.contains { $0.message.contains("Anyone?") })
    }
}
