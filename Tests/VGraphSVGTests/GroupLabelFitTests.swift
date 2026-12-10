import TestSupport
import Testing

@testable import VGraph
@testable import VGraphSVG

@Suite("Group labels, laid out and drawn")
struct GroupLabelFitTests {

    private static let long = [
        "International customer services", "Größenänderungsübersicht für Geschäftskunden", "国際顧客サービス部門の全体像と概要",
    ]

    @Test(
        "Given a label longer than its group's content, when the diagram is laid out, then the group is wide enough for it",
        arguments: long, [LayoutDirection.topToBottom, .leftToRight])
    func aLongLabelStaysInsideItsGroup(label: String, direction: LayoutDirection) throws {
        let graph = try VGraphTestApp().layoutGraph(
            """
            vgraph g: C4 "Deployment" {
                layoutDirection: \(direction.value);
                group a "\(label)" { node x: SoftwareSystem "API"; };
                group b: SoftwareSystem "\(label)" {
                    isfolded: false;
                    node y: Container "DB";
                };
            }
            """)
        #expect(graph.groups.count == 2)
        let graphvizRoundsTo = 0.5
        for group in graph.groups {
            let drawn = try #require(VSVGGroup.labelRect(of: group, in: graph))
            let box = try graph.get(group: group, attribute: Attributes.Group.layoutedBounds)
            #expect(box.maxX - drawn.maxX >= drawn.minX - box.minX - graphvizRoundsTo, "\(group.id): \(drawn) in \(box)")
        }
    }
}
