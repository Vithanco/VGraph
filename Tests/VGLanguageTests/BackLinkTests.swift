import Testing
import VGLanguage

@testable import App
@testable import VGraph

/// ADR-0042.
struct BackLinkTests {

    private func parse(_ body: String, notation: String = "CRT", views: String = "") throws -> VGraph {
        try VGraphApplication(ports: ParseOnlyPorts(logger: NoOpLogger()))
            .parseGraph("vgraph t: \(notation) \"T\" {\n\(body)\n}\n\(views)")
    }

    private func drawn(_ graph: VGraph, view: String? = nil) throws -> VGraph {
        try TransformStep.pipeline(Notations.extensionSteps)(try graph.displaying(view: view))
    }

    private func marked(_ graph: VGraph, view: String? = nil) throws -> [String] {
        let ready = try drawn(graph, view: view)
        return ready.edges.compactMap { edge in
            ready.backLinkNumber(of: edge.id).map { "\($0): \(edge.from.id)->\(edge.to.id)" }
        }.sorted()
    }

    /// `x` starts the loop a → b → c → a, so cutting c → a leaves no box without a cause.
    private let ring = """
        node x: Changeable "X"
        node a: IntermediateEffect "A"
        node b: IntermediateEffect "B"
        node c: UndesirableEffect "C"
        """
    private let ringEdges = """
        edge x -> a
        edge a -> b
        edge b -> c
        edge c -> a
        """

    private var ringLoop: String { ring + "\n" + ringEdges }

    @Test func aTreeWithoutALoopHasNone() throws {
        #expect(try marked(parse(ring + "\nedge x -> a\nedge a -> b\nedge b -> c")) == [])
    }

    @Test func theDefaultLeavesNoBoxWithoutACause() throws {
        #expect(try marked(parse(ringLoop)) == ["1: c->a"])
    }

    @Test(arguments: ["FRT", "TRT"])
    func theOtherSufficientCauseTreesHaveThem(notation: String) throws {
        #expect(try marked(parse(ringLoop, notation: notation)) == ["1: c->a"])
    }

    @Test func aVnotationKeepsWhatItExtends() throws {
        let graph = try VGraphApplication(ports: ParseOnlyPorts(logger: NoOpLogger())).parseGraph(
            "vnotation Mine extends CRT {\n}\nvgraph t: Mine \"T\" {\n\(ring)\n\(ringEdges)\n}")
        #expect(try marked(graph) == ["1: c->a"])
    }

    @Test func aChosenLinkTakesOver() throws {
        let graph = try parse(ring + "\nedge x -> a\nedge a -> b [backLink: true]\nedge b -> c\nedge c -> a")
        #expect(try marked(graph) == ["1: a->b"])
    }

    @Test func choosingALinkOffEveryLoopChangesNothing() throws {
        let graph = try parse(ring + "\nedge x -> a [backLink: true]\nedge a -> b\nedge b -> c\nedge c -> a")
        #expect(try marked(graph) == ["1: c->a"])
    }

    /// Two choices on one loop, as only hand-written VGL can have.
    @Test func aChoiceThatBreaksNothingMoreIsNotDrawn() throws {
        let graph = try parse(
            ring + "\nedge x -> a\nedge a -> b [backLink: true]\nedge b -> c [backLink: true]\nedge c -> a")
        #expect(try marked(graph) == ["1: a->b"])
    }

    @Test func twoLoopsAreNumberedInTheOrderOfTheirBackLinks() throws {
        let graph = try parse(
            ring + "\nnode d: IntermediateEffect \"D\"\nnode e: UndesirableEffect \"E\"\n" + ringEdges
                + "\nedge x -> d\nedge d -> e\nedge e -> d")
        #expect(try marked(graph) == ["1: c->a", "2: e->d"])
    }

    /// The pick on the tree the rule was tried on.
    @Test func theDemocracyTreesLoopsCloseWhereTheRuleWasTriedOut() throws {
        let graph = try parse(democracy)
        let found = try marked(graph)
        #expect(found == ["1: noWealthTax->wealth", "2: services->against"], "\(found)")
    }

    @Test func aDenseTangleIsStillCutTheSameWayEachTime() throws {
        let names = (0..<14).map { "n\($0)" }
        let nodes = names.map { "node \($0): IntermediateEffect \"\($0)\"" }
        let edges = names.indices.flatMap { i in [1, 3, 4, 5].map { "edge n\(i) -> n\((i + $0) % 14)" } }
        let graph = try parse((nodes + edges).joined(separator: "\n"))
        let first = try marked(graph)
        #expect(!first.isEmpty)
        #expect(try marked(graph) == first)
        let cut = Set(first.map { $0.split(separator: " ")[1] })
        let rest = try graph.edges.filter { cut.contains("\($0.from.id)->\($0.to.id)") }
            .reduce(graph) { try $0.deleting(edge: $1.id) }
        #expect(rest.findLoops().loops.isEmpty)
    }

    @Test func theBackLinkIsHighlightedAndTheRestOfTheLoopTinted() throws {
        let ready = try drawn(parse(ringLoop))
        #expect(try color(of: "c", "a", in: ready) == SemanticColor.backLink.lightHex)
        #expect(try color(of: "a", "b", in: ready) == SemanticColor.loopTint.lightHex)
        #expect(try color(of: "x", "a", in: ready) == "#000000")
        #expect(try ready.get(edge: edge("c", "a", in: ready).id, attribute: Attributes.Edge.style) == .dashed)
    }

    @Test func turningMarkersOffKeepsTheBackLinkButNotTheTint() throws {
        let ready = try drawn(parse("loopMarkers: none\n" + ringLoop))
        #expect(try color(of: "c", "a", in: ready) == SemanticColor.backLink.lightHex)
        #expect(try color(of: "a", "b", in: ready) == "#000000")
    }

    @Test func anAuthorsOwnColorWins() throws {
        let graph = try parse(
            ring + "\nedge x -> a\nedge a -> b [color: \"#cc0000\"]\nedge b -> c\nedge c -> a [color: \"#00cc00\"]")
        let ready = try drawn(graph)
        #expect(try color(of: "a", "b", in: ready) == "#cc0000")
        #expect(try color(of: "c", "a", in: ready) == "#00cc00")
    }

    @Test func aViewMayChooseAnother() throws {
        let graph = try parse(ringLoop)
        let id = try edge("a", "b", in: graph).id
        let chosen = try graph.declaring(view: ViewDeclaration(name: "v")).choosingBackLink(id, inView: "v")
        #expect(try marked(chosen, view: "v") == ["1: a->b"])
        #expect(try marked(chosen) == ["1: c->a"])
    }

    @Test func aDerivedEdgeStandsForAHiddenBackLink() throws {
        let graph = try parse(ringLoop, views: "vview v \"V\" {\n  exclude node c\n}")
        #expect(try marked(graph, view: "v") == ["1: b->a"])
        let ready = try drawn(graph, view: "v")
        let derived = try edge("b", "a", in: ready)
        #expect(try ready.get(edge: derived.id, attribute: Attributes.Edge.style) == .dotted)
        #expect(try color(of: "b", "a", in: ready) == SemanticColor.backLink.lightHex)
    }

    @Test func aDerivedEdgeForAnotherStretchIsOnlyTinted() throws {
        let graph = try parse(ringLoop, views: "vview v \"V\" {\n  exclude node b\n}")
        #expect(try marked(graph, view: "v") == ["1: c->a"])
        let ready = try drawn(graph, view: "v")
        #expect(try color(of: "a", "c", in: ready) == SemanticColor.loopTint.lightHex)
    }

    @Test func aLoopInsideAFoldIsNotDrawnAndOneThroughItIs() throws {
        let inside = try parse(
            "node x: Changeable \"X\"\nfolded group g \"G\" {\nnode a: IntermediateEffect \"A\"\nnode b: IntermediateEffect \"B\"\n}\nedge x -> a\nedge a -> b\nedge b -> a"
        )
        #expect(try marked(inside) == [])
        let through = try parse(
            "node x: Changeable \"X\"\nfolded group g \"G\" {\nnode a: IntermediateEffect \"A\"\nnode b: IntermediateEffect \"B\"\n}\nnode c: UndesirableEffect \"C\"\n"
                + ringEdges)
        #expect(try marked(through) == ["1: c->g"])
    }

    /// Folding a → c → b's ends together makes a circle on screen the model does not have.
    @Test func aFoldNeverMakesALoop() throws {
        let graph = try parse(
            "folded group g \"G\" {\nnode a: IntermediateEffect \"A\"\nnode b: IntermediateEffect \"B\"\n}\nnode c: IntermediateEffect \"C\"\nedge a -> c\nedge c -> b"
        )
        #expect(try marked(graph) == [])
    }

    @Test func aBundleOfFoldedLinksIsTheBackLinkIfOneOfThemIs() throws {
        let graph = try parse(
            "node x: Changeable \"X\"\nfolded group g \"G\" {\nnode a: IntermediateEffect \"A\"\nnode b: IntermediateEffect \"B\"\n}\nnode c: UndesirableEffect \"C\"\n"
                + "edge x -> a\nedge x -> b\nedge a -> b\nedge b -> c\nedge c -> a\nedge c -> b")
        #expect(try marked(graph) == ["1: c->g"])
    }

    @Test func derivedEdgesMergedByAFoldAreHighlightedIfOneClosesTheLoop() throws {
        let graph = try parse(
            """
            node x: Changeable "X"
            folded group g "G" {
              node a: IntermediateEffect "A"
              node b: IntermediateEffect "B"
            }
            node h: IntermediateEffect "H"
            node k: IntermediateEffect "K"
            node c: UndesirableEffect "C"
            edge x -> a
            edge x -> b
            edge a -> c
            edge b -> c
            edge c -> h
            edge h -> a
            edge c -> k
            edge k -> b
            """, views: "vview v \"V\" {\n  exclude node h, k\n}")
        let found = try marked(graph, view: "v")
        #expect(found == ["1: g->c", "2: c->g"], "\(found)")
        #expect(try color(of: "c", "g", in: drawn(graph, view: "v")) == SemanticColor.backLink.lightHex)
    }

    @Test func choosingReplacesAChoiceItMakesUnnecessary() throws {
        let graph = try parse(ringLoop)
        let first = try graph.choosingBackLink(edge("a", "b", in: graph).id, inView: nil)
        let second = try first.choosingBackLink(edge("b", "c", in: graph).id, inView: nil)
        #expect(try marked(second) == ["1: b->c"])
        #expect(!second.isChosenBackLink(try edge("a", "b", in: graph).id, inView: nil))
    }

    @Test func choosingKeepsAChoiceAnotherLoopNeeds() throws {
        let graph = try parse(
            ring + "\nnode d: IntermediateEffect \"D\"\nnode e: UndesirableEffect \"E\"\n" + ringEdges
                + "\nedge x -> d\nedge d -> e\nedge e -> d")
        let both = try graph.choosingBackLink(edge("d", "e", in: graph).id, inView: nil)
            .choosingBackLink(edge("b", "c", in: graph).id, inView: nil)
        #expect(try marked(both) == ["1: b->c", "2: d->e"])
    }

    @Test func theNewestChoiceIsDrawnEvenWhereAnotherLoopNeedsTheEarlierOne() throws {
        let graph = try parse(ring + "\nnode d: IntermediateEffect \"D\"\n" + ringEdges + "\nedge b -> d\nedge d -> a")
        let shared = try edge("a", "b", in: graph).id
        let second = try graph.choosingBackLink(shared, inView: nil)
            .choosingBackLink(edge("c", "a", in: graph).id, inView: nil)
        #expect(try marked(second) == ["1: c->a", "2: d->a"])
        #expect(!second.isChosenBackLink(shared, inView: nil))
    }

    @Test func parallelLinksAreChosenAndForgottenTogether() throws {
        let graph = try parse(ringLoop + "\nedge a -> b \"again\"")
        let parallel = graph.edges(from: Node(rawValue: "a"), to: Node(rawValue: "b")).map { $0.id }
        try #require(parallel.count == 2)
        let chosen = try graph.choosingBackLink(parallel[0], inView: nil)
        #expect(parallel.allSatisfy { chosen.isChosenBackLink($0, inView: nil) })
        let cleared = try chosen.forgettingBackLink(parallel[1], inView: nil)
        #expect(!parallel.contains { cleared.isChosenBackLink($0, inView: nil) })
    }

    @Test func aViewsChoiceSurvivesSavingAndOpening() throws {
        let graph = try parse(ringLoop + "\nedge a -> b \"again\"", views: "vview v \"V\" {\n}")
        let chosen = try graph.choosingBackLink(edge("a", "b", in: graph).id, inView: "v")
        let saved = try VGLExporter().export(graph: chosen)
        let opened = try reopened(chosen)
        #expect(try marked(opened, view: "v") == marked(chosen, view: "v"))
        #expect(try marked(opened) == ["1: c->a"])
        #expect(try VGLExporter().export(graph: opened) == saved)
    }

    @Test func aViewMaySetTheModelsChoiceAside() throws {
        let graph = try parse(ringLoop.replacingOccurrences(of: "edge a -> b", with: "edge a -> b [backLink: true]"), views: "vview v \"V\" {\n}")
        let chosen = try graph.choosingBackLink(edge("b", "c", in: graph).id, inView: "v")
        let opened = try reopened(chosen)
        #expect(try marked(opened, view: "v") == ["1: b->c"])
        #expect(try marked(opened) == ["1: a->b"])
    }

    @Test func aLinkOnNoLoopCannotBeChosen() throws {
        let graph = try parse(ringLoop)
        let id = try edge("x", "a", in: graph).id
        #expect(!graph.canBeBackLink(id))
        #expect(throws: VError.self) { try graph.choosingBackLink(id, inView: nil) }
    }

    @Test func lettingVithancoChooseForgetsTheChoice() throws {
        let graph = try parse(ringLoop)
        let id = try edge("a", "b", in: graph).id
        let cleared = try graph.choosingBackLink(id, inView: nil).forgettingBackLink(id, inView: nil)
        #expect(try marked(cleared) == ["1: c->a"])
    }

    private func reopened(_ graph: VGraph) throws -> VGraph {
        try VGraphParser(logger: NoOpLogger()).parse(source: VGLExporter().export(graph: graph))
    }

    private func edge(_ from: String, _ to: String, in graph: VGraph) throws -> Edge {
        try #require(graph.edges.first { $0.from.id == from && $0.to.id == to })
    }

    private func color(of from: String, _ to: String, in graph: VGraph) throws -> String {
        try graph.get(edge: edge(from, to, in: graph).id, attribute: Attributes.Edge.color).hexString.lowercased()
    }
}

private let democracy = """
        node abuses: UndesirableEffect "abuses"
        node courts: UndesirableEffect "courts"
        node parties: UndesirableEffect "parties"
        node services: UndesirableEffect "services"
        node unresolved: UndesirableEffect "unresolved"
        node young: UndesirableEffect "young"
        node threats: UndesirableEffect "threats"
        node facts: UndesirableEffect "facts"
        node noWealthTax: IntermediateEffect "noWealthTax"
        node wealth: IntermediateEffect "wealth"
        node lobby: IntermediateEffect "lobby"
        node austerity: IntermediateEffect "austerity"
        node fallBehind: IntermediateEffect "fallBehind"
        node enemies: IntermediateEffect "enemies"
        node against: IntermediateEffect "against"
        node mainstream: IntermediateEffect "mainstream"
        node owners: IntermediateEffect "owners"
        node scrutiny: IntermediateEffect "scrutiny"
        node strain: Given "strain"
        node shares: Given "shares"
        node migration: Given "migration"
        node shortTerm: Given "shortTerm"
        node quiet: Changeable "quiet"
        node compete: Changeable "compete"
        node ownLimits: Changeable "ownLimits"
        node newsMoney: Changeable "newsMoney"
        node platforms: Changeable "platforms"
        node route: Changeable "route"
        node rewrite: Changeable "rewrite"
        node andTax: AndJunctor
        node andCuts: AndJunctor
        node andOwn: AndJunctor
        node andFacts: AndJunctor
        node andReform: AndJunctor
        node andErode: AndJunctor
        edge lobby -> andTax
        edge quiet -> andTax
        edge andTax -> noWealthTax
        edge compete -> noWealthTax
        edge noWealthTax -> wealth
        edge shares -> wealth
        edge wealth -> lobby
        edge strain -> andCuts
        edge noWealthTax -> andCuts
        edge andCuts -> austerity
        edge austerity -> services
        edge austerity -> fallBehind
        edge fallBehind -> against
        edge fallBehind -> enemies
        edge migration -> enemies
        edge migration -> against
        edge services -> against
        edge enemies -> against
        edge enemies -> threats
        edge against -> mainstream
        edge mainstream -> andReform
        edge shortTerm -> andReform
        edge andReform -> unresolved
        edge unresolved -> young
        edge unresolved -> services
        edge against -> parties
        edge parties -> andErode
        edge route -> andErode
        edge rewrite -> andErode
        edge andErode -> courts
        edge courts -> abuses
        edge wealth -> andOwn
        edge ownLimits -> andOwn
        edge andOwn -> owners
        edge owners -> scrutiny
        edge newsMoney -> scrutiny
        edge scrutiny -> abuses
        edge scrutiny -> andFacts
        edge platforms -> andFacts
        edge andFacts -> facts
    """
