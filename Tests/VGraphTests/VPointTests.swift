import Testing

@testable import VGraph

struct VPointTests {

    @Test func pointsAddAndScaleAsVectors() {
        #expect(VPoint(x: 1, y: 2) + VPoint(x: 3, y: 4) == VPoint(x: 4, y: 6))
        #expect(VPoint(x: 1, y: -2) * 3 == VPoint(x: 3, y: -6))
    }

    @Test func aVectorsLengthIsItsDistanceFromTheOrigin() {
        #expect(VPoint(x: 3, y: 4).length == 5)
    }
}
