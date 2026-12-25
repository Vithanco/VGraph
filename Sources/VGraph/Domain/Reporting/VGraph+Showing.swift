extension VGraph {
    /// The graph to draw for a figure that shows only what `rules` choose.
    func showing(_ rules: [ViewRule]) throws(VError) -> VGraph {
        // The space keeps it from being the name of a view the author declared.
        let name = "report figure"
        return try declaring(view: ViewDeclaration(name: name, rules: rules)).displaying(view: name)
    }
}
