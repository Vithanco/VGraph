import Testing
import VGraph

/// A node whose box starts at y 100: a chip from x 10 to 60 across the top, and
/// the body 11 below the box top.
private let chip = VRect(x: 10, y: 100, width: 50, height: 22)
private let body = VRect(x: 0, y: 111, width: 200, height: 60)

/// Graphviz stops the line one arrow length short of the box top and puts the tip on it.
private func arrivingStraightDown(atX x: Double) -> EdgeLayoutData {
    EdgeLayoutData(
        splinePoints: [VPoint(x: x, y: 0), VPoint(x: x, y: 30), VPoint(x: x, y: 60), VPoint(x: x, y: 90)],
        arrowHead: ArrowHeadData(
            shape: .polygon(points: [VPoint(x: x, y: 100), VPoint(x: x - 3.5, y: 90), VPoint(x: x + 3.5, y: 90)]),
            color: "#000000"))
}

@Suite("Edge ends meet a node's visible outline")
struct EdgeEndsMeetOutlineTests {

    @Test("Given an arrow that stops at a node's box beside its chip, when fitted, then the arrow and its line move on to the body")
    func anArrowBesideTheChipReachesTheBody() {
        let fitted = arrivingStraightDown(atX: 100).meeting(tailOutline: [], headOutline: [chip, body])

        #expect(
            fitted.arrowHead?.shape
                == .polygon(points: [VPoint(x: 100, y: 111), VPoint(x: 96.5, y: 101), VPoint(x: 103.5, y: 101)]))
        #expect(fitted.splinePoints.last == VPoint(x: 100, y: 101))
    }

    @Test("Given an arrow that lands on the chip, when fitted, then it stays where it is")
    func anArrowOnTheChipStays() {
        let edge = arrivingStraightDown(atX: 30)

        #expect(edge.meeting(tailOutline: [], headOutline: [chip, body]) == edge)
    }

    @Test("Given an arrow that stops 0.6 short of a plain box, as Graphviz leaves room for the node's pen, when fitted, then it stays where it is")
    func anArrowAtGraphvizsPenMarginStays() {
        let edge = arrivingStraightDown(atX: 100)

        #expect(edge.meeting(tailOutline: [], headOutline: [VRect(x: 0, y: 100.6, width: 200, height: 60)]) == edge)
    }

    @Test("Given a line leaving a node's box beside its chip, when fitted, then it starts at the body")
    func aLineBesideTheChipLeavesFromTheBody() {
        let edge = EdgeLayoutData(
            splinePoints: [VPoint(x: 100, y: 100), VPoint(x: 100, y: 70), VPoint(x: 100, y: 40), VPoint(x: 100, y: 0)])

        #expect(edge.meeting(tailOutline: [chip, body], headOutline: []).splinePoints.first == VPoint(x: 100, y: 111))
    }
}
