import Testing

@testable import VGLanguage
@testable import VGraph

@Suite("Manual layout in VGL")
struct ManualLayoutVGLTest {

    private func parse(_ source: String) throws -> VGraph {
        try VGraphParser(logger: NoOpLogger()).parse(source: source)
    }

    private func offsite(_ settings: String, position: String = "", view: String = "") -> String {
        """
        vgraph offsite: IBIS "Team offsite" {
        	\(settings)
        	node where: Question "Where should we hold the offsite?"\(position)
        	node hut: Answer "In the hut"
        	edge where -> hut
        }
        \(view)
        """
    }

    private func warnings(_ source: String) throws -> [String] {
        try Notations.analyzeQuality(graph: parse(source)).warnings.map { $0.message }.filter { $0.contains("layout") }
    }

    private let question = Node(rawValue: "where")

    @Test("Given a manual layout with a position, when parsed and exported, then both come back as written")
    func roundTrips() throws {
        let graph = try parse(offsite("layout: manual", position: #" [position: "40,220.5"]"#))
        #expect(graph.isLaidOutByHand)
        #expect(graph.position(of: question) == VPoint(x: 40, y: 220.5))
        #expect(graph.position(of: Node(rawValue: "hut")) == nil)

        let exported = try VGLExporter().export(graph: graph)
        #expect(exported.contains("\tlayout: manual\n"))
        #expect(exported.contains(#"[position: "40,220.5"]"#))
        #expect(try VGLExporter().export(graph: parse(exported)) == exported)
    }

    @Test("Given a diagram that says nothing about its layout, or auto, then it arranges itself and export leaves the setting out")
    func startsAutomatic() throws {
        for settings in ["", "layout: auto"] {
            let graph = try parse(offsite(settings))
            #expect(!graph.isLaidOutByHand)
            #expect(try !VGLExporter().export(graph: graph).contains("layout"))
        }
    }

    @Test("Given layout with a direction, which is how layoutDirection used to be spelled, then it is still the direction")
    func theOlderDirectionStillReads() throws {
        for written in ["layout: leftToRight", "layout: LR"] {
            let graph = try parse(offsite(written))
            #expect(try graph.get(attribute: Attributes.Group.layoutDirection) == .leftToRight)
            #expect(!graph.isLaidOutByHand)
        }
        let both = try parse(offsite("layout: manual\n\tlayout: leftToRight"))
        #expect(try both.get(attribute: Attributes.Group.layoutDirection) == .leftToRight)
        #expect(both.isLaidOutByHand)
    }

    @Test("Given a position that is not two numbers, then a warning says so and the node counts as having none")
    func aBadPositionIsReported() throws {
        let source = offsite("layout: manual", position: #" [position: "left"]"#)
        #expect(try parse(source).position(of: question) == nil)
        #expect(
            try Notations.analyzeQuality(graph: parse(source)).warnings.map { $0.message }.contains(
                #"Node "Where should we hold the offsite?" has position "left", which is not a valid Position"#))
    }

    @Test("Given positions in a diagram that arranges itself, then one warning says that they are not used")
    func positionsWithoutManualLayoutAreReported() throws {
        let position = #" [position: "40,220"]"#
        #expect(
            try warnings(offsite("", position: position))
                == ["1 node has a position, but this diagram arranges itself: only layout: manual uses positions"])
        #expect(try warnings(offsite("layout: manual", position: position)).isEmpty)
        #expect(try warnings(offsite("layout: manual")).isEmpty)
    }

    @Test("Given a view of a manual diagram, then it is manual too, unless it says auto")
    func aViewMayArrangeItself() throws {
        let graph = try parse(offsite("layout: manual", view: "vview same {}\nvview loose [layout: auto] {}"))
        #expect(try graph.displaying(view: "same").isLaidOutByHand)
        #expect(try !graph.displaying(view: "loose").isLaidOutByHand)
    }

    @Test("Given a view that says manual in a diagram that arranges itself, then it arranges itself and a warning says why")
    func aViewCannotBeManualOnItsOwn() throws {
        let source = offsite("", view: "vview v [layout: manual] {}")
        #expect(try !parse(source).displaying(view: "v").isLaidOutByHand)
        #expect(
            try warnings(source)
                == [#"View "v" says layout: manual, but only the whole diagram can: a node has one position in all views"#])
    }

    @Test("Given a position in a view, then it is refused")
    func aViewSetsNoPosition() throws {
        #expect(throws: VError.self) {
            try parse(offsite("layout: manual", view: #"vview v { node where [position: "1,2"] }"#))
        }
    }
}
