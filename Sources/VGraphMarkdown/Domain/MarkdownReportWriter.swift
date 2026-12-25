import VGraph

public struct MarkdownReportWriter: ForWriteAReport {
    public init() {}

    public func write(_ report: Report, pictures: [String]) -> String {
        var names = pictures[...]
        let blocks = report.blocks.flatMap { Self.lines(of: $0, depth: 2, pictures: &names) }
        return (["# \(MarkdownText.escaped(report.title))"] + blocks).joined(separator: "\n\n") + "\n"
    }

    private static func lines(of block: Report.Block, depth: Int, pictures: inout ArraySlice<String>) -> [String] {
        switch block {
        case .section(let title, let blocks):
            let heading = String(repeating: "#", count: min(depth, 6)) + " " + MarkdownText.escaped(title)
            var result = [heading]
            for block in blocks { result += lines(of: block, depth: depth + 1, pictures: &pictures) }
            return result
        case .paragraph(let runs):
            return [MarkdownText.line(runs)]
        case .list(let entries):
            return [entries.flatMap { lines(of: $0, indent: "") }.joined(separator: "\n")]
        case .table(let header, let rows):
            let head = [row(header.map { MarkdownText.cell([.plain($0)]) }), row(header.map { _ in "---" })]
            return [(head + rows.map { row($0.map { MarkdownText.cell($0) }) }).joined(separator: "\n")]
        case .figure(let figure):
            return pictures.popFirst().map { ["!" + MarkdownText.link(figure.caption, to: $0)] } ?? []
        }
    }

    private static func lines(of entry: Report.Entry, indent: String) -> [String] {
        ["\(indent)- \(MarkdownText.line(entry.text))"] + entry.entries.flatMap { lines(of: $0, indent: indent + "  ") }
    }

    private static func row(_ cells: [String]) -> String {
        "| \(cells.joined(separator: " | ")) |"
    }
}
