extension Sequence {

    /// `reduce` for a step that throws `VError`; the standard one rethrows
    /// untyped, which a `throws(VError)` caller cannot propagate.
    func folding<Result>(
        _ initial: Result, _ step: (Result, Element) throws(VError) -> Result
    ) throws(VError) -> Result {
        var result = initial
        for element in self { result = try step(result, element) }
        return result
    }
}

extension Sequence where Element: Hashable {
    public func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}

extension Array where Element: Hashable {
    var firstPositions: [Element: Int] {
        Dictionary(zip(self, indices), uniquingKeysWith: { first, _ in first })
    }
}
