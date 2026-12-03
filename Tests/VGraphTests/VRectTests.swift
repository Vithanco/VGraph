import Testing

@testable import VGraph

struct VRectTests {

    private let box = VRect(x: 0, y: 0, width: 10, height: 10)

    @Test func rectanglesThatShareAreaIntersect() {
        #expect(box.intersects(VRect(x: 5, y: 5, width: 10, height: 10)))
        #expect(box.overlapArea(with: VRect(x: 5, y: 5, width: 10, height: 10)) == 25)
    }

    @Test func rectanglesThatOnlyTouchDoNotIntersect() {
        #expect(!box.intersects(VRect(x: 10, y: 0, width: 10, height: 10)))
        #expect(box.overlapArea(with: VRect(x: 10, y: 0, width: 10, height: 10)) == 0)
    }

    @Test func rectanglesApartHaveNoOverlap() {
        #expect(!box.intersects(VRect(x: 20, y: 20, width: 5, height: 5)))
        #expect(box.overlapArea(with: VRect(x: 20, y: 0, width: 5, height: 5)) == 0)
    }
}
