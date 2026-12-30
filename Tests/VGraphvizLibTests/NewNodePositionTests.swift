import TestSupport
import Testing
import VGraph

@testable import VGraphvizLib

/// Where a node without a position goes in a [[Manual layout]] (ADR-0049).
@Suite("A node without a position")
struct NewNodePositionTests {

    private let app = VGraphTestApp()

    private func map(_ more: String, settings: String = "") -> String {
        """
        vgraph t: IBIS "Team offsite" {
            layout: manual; \(settings)
            node where: Question "Where should we hold the offsite?" [position: "300,0"];
            node hut: Answer "In the hut" [position: "200,130"];
            node city: Answer "In the city" [position: "420,130"];
            edge where -> hut; edge where -> city;
            \(more)
        }
        """
    }

    private func boxes(_ source: String) throws -> [String: VRect] {
        let graph = try app.layoutGraph(source)
        return Dictionary(uniqueKeysWithValues: try graph.nodes.map { ($0.id, try #require(graph.layoutedBox(of: $0))) })
    }

    private func expectNoOverlap(_ boxes: [String: VRect], _ source: SourceLocation = #_sourceLocation) {
        for (one, first) in boxes {
            for (other, second) in boxes where one < other {
                #expect(!first.intersects(second), "\(one) and \(other)", sourceLocation: source)
            }
        }
    }

    @Test("Given a new answer, then it stands in the row of the others, and no node moves")
    func aNewSiblingJoinsTheRow() throws {
        let boxes = try boxes(map(#"node boat: Answer "On a boat"; edge where -> boat;"#))
        let (hut, city, boat) = (try #require(boxes["hut"]), try #require(boxes["city"]), try #require(boxes["boat"]))
        #expect(abs(hut.minX - 200) < 0.05 && abs(city.minX - 420) < 0.05)
        #expect(abs(boat.minY - hut.minY) < 1)
        #expect(
            boat.minX > hut.maxX && boat.maxX < city.minX || boat.minX > city.maxX && boat.minX < city.maxX + 40
                || boat.maxX < hut.minX && boat.maxX > hut.minX - 40)
        expectNoOverlap(boxes)
    }

    @Test(
        "Given a reading direction, then what a node leads to comes after it and what leads to it before",
        arguments: [
            "topToBottom", "bottomToTop", "leftToRight", "rightToLeft",
        ])
    func followsTheReadingDirection(direction: String) throws {
        let boxes = try boxes(
            """
            vgraph t: IBIS "T" {
                layout: manual; layoutDirection: \(direction);
                node q: Question "Why?" [position: "0,0"];
                node before: Question "What now?"; node after: Answer "Because";
                edge before -> q; edge q -> after;
            }
            """)
        let (before, q, after) = (try #require(boxes["before"]), try #require(boxes["q"]), try #require(boxes["after"]))
        switch direction {
        case "topToBottom": #expect(before.maxY < q.minY && after.minY > q.maxY && abs(after.midX - q.midX) < 1)
        case "bottomToTop": #expect(before.minY > q.maxY && after.maxY < q.minY && abs(after.midX - q.midX) < 1)
        case "leftToRight": #expect(before.maxX < q.minX && after.minX > q.maxX && abs(after.midY - q.midY) < 1)
        default: #expect(before.minX > q.maxX && after.maxX < q.minX && abs(after.midY - q.midY) < 1)
        }
    }

    @Test("Given a map that grows to both sides, then a new branch grows away from the middle")
    func growsAwayFromTheMiddle() throws {
        let boxes = try boxes(
            """
            vgraph t: IBIS "T" {
                layout: manual; layoutDirection: bothSides;
                node q: Question "Why?" [position: "0,0"];
                node left: Answer "Left" [position: "-200,0"]; node right: Answer "Right" [position: "200,0"];
                edge q -> left; edge q -> right;
                node l: Pro "Further left"; edge left -> l;
                node r: Pro "Further right"; edge right -> r;
            }
            """)
        #expect(try #require(boxes["l"]).maxX < -200)
        #expect(try #require(boxes["r"]).minX > 200)
    }

    @Test("Given a node put into an edge, then it stands between the two ends")
    func aSplitStandsBetween() throws {
        let boxes = try boxes(
            """
            vgraph t: IBIS "T" {
                layout: manual;
                node q: Question "Why?" [position: "0,0"]; node a: Pro "Because" [position: "300,400"];
                node middle: Answer "In between"; edge q -> middle; edge middle -> a;
            }
            """)
        let middle = try #require(boxes["middle"])
        #expect(abs(middle.midX - (boxes["q"]!.midX + boxes["a"]!.midX) / 2) < 25)
        #expect(abs(middle.midY - (boxes["q"]!.midY + boxes["a"]!.midY) / 2) < 25)
    }

    @Test("Given an edge where the new node would go, then the node leaves it clear")
    func leavesEdgesClear() throws {
        let source = map(
            """
            node pro: Pro "Cheap" [position: "200,420"]; edge hut -> pro;
            node con: Con "Cold"; edge hut -> con;
            """)
        let graph = try app.layoutGraph(source)
        let con = try #require(graph.layoutedBox(of: Node(rawValue: "con")))
        let line = try graph.get(
            edge: #require(graph.edges.first { $0.to.id == "pro" }).id, attribute: Attributes.Edge.layoutData)
        #expect(!line.splinePoints.contains { con.contains($0) })
        #expect(con.minY > 130 + 40)
        #expect(con.maxX < line.splinePoints.map { $0.x }.min()! || con.minX > line.splinePoints.map { $0.x }.max()!)
    }

    @Test("Given a node that hangs on nothing, then it goes below everything")
    func aLooseNodeGoesBelow() throws {
        let boxes = try boxes(map(#"node loose: Question "Something else?""#))
        #expect(try #require(boxes["loose"]).minY > #require(boxes["hut"]).maxY)
    }

    @Test("Given a new node in a group, then it stays with the group, and one outside stays out of the frame")
    func groupsKeepTheirOwn() throws {
        let graph = try app.layoutGraph(
            map(
                """
                group money "Money" {
                    node cheap: Pro "Cheap" [position: "120,260"];
                    node grant: Pro "There is a grant for it";
                    node loose: Con "No";
                }
                node cold: Con "Cold"; edge hut -> cold; edge city -> grant;
                """))
        let frame = try graph.get(group: Group(rawValue: "money"), attribute: Attributes.Group.layoutedBounds)
        let members = ["cheap", "grant", "loose"]
        for node in graph.nodes {
            let box = try #require(graph.layoutedBox(of: node))
            #expect(frame.intersects(box) == members.contains(node.id), "\(node.id)")
        }
        #expect(frame.width < 500 && frame.height < 400)
    }

    @Test("Given many new nodes, then none covers another, each is on whole points, and it comes out the same every time")
    func manyNewNodes() throws {
        let more = (1...30).map { index in
            let parent = index <= 6 ? ["where", "hut", "city"][index % 3] : "n\(index / 3)"
            return "node n\(index): Question \"New one \(index)?\"; edge \(parent) -> n\(index);"
        }.joined(separator: "\n")
        let first = try boxes(map(more))
        expectNoOverlap(first)
        #expect(first.values.allSatisfy { abs($0.minX - $0.minX.rounded()) < 0.05 && abs($0.minY - $0.minY.rounded()) < 0.05 })
        #expect(abs(first["where"]!.minX - 300) < 0.05)
        #expect(try boxes(map(more)) == first)
    }

    @Test("Given a manual diagram without any position, then it looks as if it had arranged itself")
    func withoutAnyPositionItIsArranged() throws {
        func source(_ setting: String) -> String {
            """
            vgraph t: IBIS "T" { \(setting)
                node q: Question "Why?"; node a: Answer "Because"; node b: Answer "Why not";
                edge q -> a; edge q -> b;
            }
            """
        }
        let manual = try boxes(source("layout: manual;"))
        let auto = try boxes(source(""))
        for (id, box) in auto {
            #expect(abs(box.minX - manual[id]!.minX) < 1 && abs(box.minY - manual[id]!.minY) < 1, "\(id)")
        }
    }
}

extension VRect {
    fileprivate func contains(_ point: VPoint) -> Bool {
        minX < point.x && point.x < maxX && minY < point.y && point.y < maxY
    }
}
