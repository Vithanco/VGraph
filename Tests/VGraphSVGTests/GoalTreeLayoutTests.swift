import TestSupport
import Testing

@testable import App
@testable import VGraph

@Suite struct GoalTreeLayoutTests {

    private func distanceFromTop(of node: String, in graph: VGraph) throws -> Double {
        try graph.get(node: .init(rawValue: node), attribute: Attributes.Node.layoutedPos).y
    }

    @Test func theGoalIsAtTheTopAndWhatItNeedsIsBelow() throws {
        let graph = try VGraphTestApp().layoutGraph(
            """
            vgraph cafe: GoalTree "A small café" {
                node goal: Goal "I can live from my café";
                node guests: CriticalSuccessFactor "Enough guests";
                node coffee: NecessaryCondition "Good coffee";
                edge guests -> goal;
                edge coffee -> guests;
            }
            """)
        let goal = try distanceFromTop(of: "goal", in: graph)
        let guests = try distanceFromTop(of: "guests", in: graph)
        let coffee = try distanceFromTop(of: "coffee", in: graph)

        #expect(goal < guests)
        #expect(guests < coffee)
    }
}
