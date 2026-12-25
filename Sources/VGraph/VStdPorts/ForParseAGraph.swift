/// This is the main use case interface for the Parser module
public protocol VForParseAGraph {
    func parse(source: String) throws(VError) -> VGraph
    /// A reach on its own, written as in a view: `upstream all`, `+1`.
    func reach(_ text: String) throws(VError) -> Selector.Reach
}
