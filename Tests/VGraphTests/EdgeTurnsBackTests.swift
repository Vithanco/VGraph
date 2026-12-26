import Testing

@testable import VGraph

/// A route through `corners`, each leg drawn as a straight cubic segment.
private func route(_ corners: [(Double, Double)]) -> EdgeLayoutData {
    let points = corners.map { VPoint(x: $0.0, y: $0.1) }
    var spline = [points[0]]
    for (from, to) in zip(points, points.dropFirst()) {
        spline += [1.0 / 3, 2.0 / 3].map { VPoint(x: from.x + (to.x - from.x) * $0, y: from.y + (to.y - from.y) * $0) }
        spline.append(to)
    }
    return EdgeLayoutData(splinePoints: spline)
}

struct EdgeTurnsBackTests {
    @Test func aStraightLineNeverTurnsBack() {
        #expect(route([(0, 0), (0, 100)]).turnsBack(in: .topToBottom) == 0)
    }

    @Test func eachChangeOfSidewaysDirectionCounts() {
        let zigzag = route([(0, 0), (40, 25), (0, 50), (40, 75), (0, 100)])
        #expect(zigzag.turnsBack(in: .topToBottom) == 3)
        #expect(zigzag.turnsBack(in: .bottomToTop) == 3)
    }

    @Test func sidewaysIsAcrossTheRanks() {
        let zigzag = route([(0, 0), (25, 40), (50, 0), (75, 40), (100, 0)])
        #expect(zigzag.turnsBack(in: .topToBottom) == 0)
        #expect(zigzag.turnsBack(in: .leftToRight) == 3)
        #expect(zigzag.turnsBack(in: .rightToLeft) == 3)
        #expect(zigzag.turnsBack(in: .bothSides) == 3)
    }

    @Test func aRadialLayoutHasNoRanksToWindAcross() {
        #expect(route([(0, 0), (40, 25), (0, 50), (40, 75), (0, 100)]).turnsBack(in: .radial) == 0)
    }

    @Test func aWobbleOfAPointOrTwoDoesNotCount() {
        #expect(route([(0, 0), (2, 25), (0, 50), (2, 75), (0, 100)]).turnsBack(in: .topToBottom) == 0)
    }
}
