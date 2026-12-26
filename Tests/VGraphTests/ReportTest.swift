import Testing
import VGraph

struct ReportTest {
    @Test func aTableIsMadeFromElementsAndColumns() {
        let table = Report.Block.table(
            of: ["one", "three"],
            [
                Report.Column("Word") { [.strong($0)] },
                Report.Column("Length") { [.plain("\($0.count)")] },
            ])
        guard case .table(let header, let rows) = table else {
            Issue.record("not a table")
            return
        }
        #expect(header == ["Word", "Length"])
        #expect(rows == [[[.strong("one")], [.plain("3")]], [[.strong("three")], [.plain("5")]]])
    }
}
