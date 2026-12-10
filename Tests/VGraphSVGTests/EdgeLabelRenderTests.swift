import TestSupport
import Testing

@testable import VGraph
@testable import VGraphSVG

@Suite("Edge labels, laid out and drawn")
struct EdgeLabelRenderTests {

    /// What these labels average in DM Sans Italic, in ems. `charWidthRatio` is
    /// for sizing boxes and errs on the wide side.
    private static let italicCharacterWidth = 0.5

    private static let banking = """
        vgraph g: C4 "Banking" {
            node customer: Person "Customer";
            node staff: Person "Back Office Staff";
            node ibs: SoftwareSystem "Internet Banking System";
            node mail: SoftwareSystem "E-mail System";
            node cbs: SoftwareSystem "Core Banking System";
            edge customer -> ibs "Views account balances and makes payments using";
            edge staff -> cbs "Investigate and troubleshoot problems using";
            edge ibs -> cbs "Requests a list of bank accounts from";
            edge ibs -> mail "Sends e-mails to customers using";
            edge mail -> customer "Sends e-mails to";
        }
        """

    private static let sideways = """
        vgraph g: C4 "Banking" {
            layoutDirection: leftToRight;
            node ibs: SoftwareSystem "Internet Banking System";
            node statements: SoftwareSystem "Statements";
            node store: SoftwareSystem "Store";
            node cbs: SoftwareSystem "Core Banking System";
            edge ibs -> statements "Requests statements from";
            edge ibs -> store "Reads from and writes to";
            edge ibs -> cbs "Makes transactions using";
        }
        """

    @Test("Given a long edge label, when the diagram is rendered, then it is drawn over several lines")
    func aLongLabelIsDrawnOverSeveralLines() throws {
        let svg = try VGraphTestApp().renderGraph(Self.banking).rendered
        #expect(svg.contains(">Views account balances</tspan>"))
        #expect(svg.contains(">and makes payments using</tspan>"))
    }

    /// Graphviz starts a label at its line and lets the line bend into it.
    @Test(
        "Given labelled edges running down or sideways, when they are laid out, then none runs through its own label",
        arguments: [banking, sideways])
    func noEdgeRunsThroughItsOwnLabel(source: String) throws {
        let graph = try VGraphTestApp().layoutGraph(source)
        for edge in graph.edges {
            let layout = try graph.get(edge: edge.id, attribute: Attributes.Edge.layoutData)
            let lines = try graph.get(edge: edge.id, attribute: Attributes.Edge.wrappedText)
            try #require(!lines.isEmpty)
            let centre = try #require(layout.label).position
            let font = graph.font(of: edge)
            let boxes = lines.enumerated().map { index, line in
                let width = Double(line.count) * font.size * Self.italicCharacterWidth
                let middle = centre.y + (Double(index) - Double(lines.count - 1) / 2) * font.size * 1.2
                return VRect(x: centre.x - width / 2, y: middle - font.size / 2, width: width, height: font.size)
            }
            let crossed = points(along: layout.splinePoints).contains { point in
                boxes.contains { $0.minX < point.x && point.x < $0.maxX && $0.minY < point.y && point.y < $0.maxY }
            }
            #expect(!crossed, "\(edge.from) -> \(edge.to) runs through \(lines)")
        }
    }

    private func points(along controls: [VPoint]) -> [VPoint] {
        stride(from: 0, to: controls.count - 1, by: 3).flatMap { i in
            (0...64).map { step in
                let t = Double(step) / 64
                let u = 1 - t
                return controls[i] * (u * u * u) + controls[i + 1] * (3 * u * u * t)
                    + controls[i + 2] * (3 * u * t * t) + controls[i + 3] * (t * t * t)
            }
        }
    }
}
