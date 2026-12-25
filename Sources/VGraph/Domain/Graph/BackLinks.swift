// Where the loops of a diagram drawn in one direction are drawn as closing
// (ADR-0042). Worked on plain indices, so that trying many cuts stays cheap.

/// One link per ordered pair of nodes: parallel edges close a loop together.
struct LoopLinks {
    fileprivate let network: Network
    fileprivate let position: [Node: Int]
    private let linkOfPair: [Link: Int]

    init(of graph: VGraph) {
        let nodes = graph.nodes
        let position = Dictionary(zip(nodes, nodes.indices), uniquingKeysWith: { first, _ in first })
        let links = graph.inDeclarationOrder(graph.edges).compactMap { edge -> Link? in
            guard let from = position[edge.from], let to = position[edge.to] else { return nil }
            return Link(from: from, to: to)
        }.uniqued()
        self.network = Network(nodeCount: nodes.count, links: links)
        self.position = position
        self.linkOfPair = Dictionary(zip(links, links.indices), uniquingKeysWith: { first, _ in first })
    }

    var haveLoop: Bool { network.anyLoop(without: [], inside: Array(0..<network.nodeCount)) != nil }

    func closesLoop(_ edge: Edge) -> Bool {
        link(from: edge.from, to: edge.to).map { network.closesLoop($0, without: []) } ?? false
    }

    fileprivate func link(from: Node, to: Node) -> Int? {
        guard let from = position[from], let to = position[to] else { return nil }
        return linkOfPair[Link(from: from, to: to)]
    }

    func needed(among others: [Edge], given chosen: Edge) -> Set<Edge.Id> {
        guard let first = link(from: chosen.from, to: chosen.to) else { return [] }
        let indices = others.compactMap { link(from: $0.from, to: $0.to) }.filter { $0 != first }
        let kept = Set(network.needed(among: indices.sorted(), given: [first]))
        return Set(others.filter { link(from: $0.from, to: $0.to).map { kept.contains($0) } ?? false }.map { $0.id })
    }
}

struct BackLinks {
    private let links: LoopLinks
    private let component: [Int]
    /// In declaration order: a back link's number is its place in here.
    private let cut: [Int]
    private let reaches: [(ahead: [Bool], behind: [Bool])]

    private var network: Network { links.network }

    init(among links: LoopLinks, choices: [Edge], effects: [Node]) {
        let network = links.network
        let chosen = Set(choices.compactMap { links.link(from: $0.from, to: $0.to) }).sorted()
        let cut = DefaultCut(
            network: network, kept: network.needed(among: chosen, given: []),
            effects: effects.compactMap { links.position[$0] }
        ).links
        let without = Set(cut)
        self.links = links
        self.component = network.components(without: [])
        self.cut = cut
        self.reaches = cut.map {
            let link = network.links[$0]
            return (network.reachable(from: link.to, without: without), network.reaching(link.from, without: without))
        }
    }

    /// Only for a pair joined by a link or a hidden stretch: sharing a component
    /// says nothing about any other.
    func isOnLoop(from: Node, to: Node) -> Bool {
        guard let from = links.position[from], let to = links.position[to] else { return false }
        return component[from] == component[to]
    }

    func number(from: Node, to: Node) -> Int? {
        links.link(from: from, to: to).flatMap { cut.firstIndex(of: $0) }.map { $0 + 1 }
    }

    /// A hidden stretch may hold a back link and still offer a way round it, so it
    /// counts only if its far end leads back to its near one without any.
    func number(from: Node, through hidden: Set<Node>, to: Node) -> Int? {
        guard let start = links.position[from], let end = links.position[to] else { return nil }
        let inside = Set(hidden.compactMap { links.position[$0] })
        let without = Set(cut)
        guard start == end || network.reachable(from: end, without: without)[start] else { return nil }
        let ahead = network.reachable(from: start, within: inside)
        let behind = network.reaching(end, within: inside)
        return cut.firstIndex { ahead[network.links[$0].from] && behind[network.links[$0].to] }.map { $0 + 1 }
    }

    /// A loop that closes at several back links belongs to none of them.
    func loops(from: Node, to: Node) -> [Int] {
        if let own = number(from: from, to: to) { return [own] }
        guard let from = links.position[from], let to = links.position[to] else { return [] }
        return reaches.enumerated().compactMap { index, reach in
            reach.ahead[from] && reach.behind[to] ? index + 1 : nil
        }
    }
}

extension BackLinks {
    /// One for each back link, on the loops that close there and nowhere else.
    func notes(lasting: Set<Node>) -> [String] {
        let isLasting = Set(lasting.compactMap { links.position[$0] })
        return zip(cut, reaches).map { index, reach in
            let link = network.links[index]
            let nodes = (0..<network.nodeCount).filter { reach.ahead[$0] && reach.behind[$0] }
            if nodes.allSatisfy({ isLasting.contains($0) }) {
                return "It is self-sustaining: it goes on without any root cause."
            }
            let within = isLasting.contains(link.to) && isLasting.contains(link.from)
            return within && network.reachable(from: link.to, without: Set(cut), within: isLasting)[link.from]
                ? "It stands for several loops, self-sustaining and dependent ones."
                : "It is dependent: it stops without a root cause outside it."
        }
    }
}

private struct Link: Hashable {
    let from: Int
    let to: Int
}

/// Iterative throughout: the wasm stack is small.
private struct Network {
    let nodeCount: Int
    let links: [Link]
    let leaving: [[Int]]
    let entering: [[Int]]

    init(nodeCount: Int, links: [Link]) {
        var leaving = [[Int]](repeating: [], count: nodeCount)
        var entering = [[Int]](repeating: [], count: nodeCount)
        for (index, link) in links.enumerated() {
            leaving[link.from].append(index)
            entering[link.to].append(index)
        }
        self.nodeCount = nodeCount
        self.links = links
        self.leaving = leaving
        self.entering = entering
    }

    func reachable(from start: Int, without cut: Set<Int> = [], within: Set<Int>? = nil) -> [Bool] {
        spreading(from: start, along: leaving, without: cut, within: within) { links[$0].to }
    }

    func reaching(_ end: Int, without cut: Set<Int> = [], within: Set<Int>? = nil) -> [Bool] {
        spreading(from: end, along: entering, without: cut, within: within) { links[$0].from }
    }

    private func spreading(
        from start: Int, along adjacent: [[Int]], without cut: Set<Int>, within: Set<Int>?, next: (Int) -> Int
    ) -> [Bool] {
        var seen = [Bool](repeating: false, count: nodeCount)
        seen[start] = true
        var pending = [start]
        while let node = pending.popLast() {
            for link in adjacent[node] where !cut.contains(link) {
                let target = next(link)
                guard !seen[target], within?.contains(target) ?? true else { continue }
                seen[target] = true
                pending.append(target)
            }
        }
        return seen
    }

    func closesLoop(_ link: Int, without cut: Set<Int>) -> Bool {
        reachable(from: links[link].to, without: cut)[links[link].from]
    }

    func needed(among candidates: [Int], given: Set<Int>) -> [Int] {
        candidates.reversed().reduce(candidates) { kept, link in
            let others = given.union(kept).subtracting([link])
            return closesLoop(link, without: others) ? kept : kept.filter { $0 != link }
        }
    }

    func components(without cut: Set<Int>) -> [Int] {
        stronglyConnectedComponents(leaving.map { $0.filter { !cut.contains($0) }.map { links[$0].to } })
    }

    func anyLoop(without cut: Set<Int>, inside: [Int]) -> [Int]? {
        var isInside = [Bool](repeating: false, count: nodeCount)
        for node in inside { isInside[node] = true }
        var state = [Int](repeating: 0, count: nodeCount)  // 1 on the path, 2 finished
        for root in inside where state[root] == 0 {
            state[root] = 1
            var path: [(node: Int, next: Int, via: Int)] = [(root, 0, -1)]
            while let top = path.last {
                guard top.next < leaving[top.node].count else {
                    state[top.node] = 2
                    path.removeLast()
                    continue
                }
                path[path.count - 1].next += 1
                let link = leaving[top.node][top.next]
                let target = links[link].to
                guard !cut.contains(link), isInside[target] else { continue }
                if state[target] == 1 {
                    let start = path.firstIndex { $0.node == target } ?? 0
                    return path[(start + 1)...].map { $0.via } + [link]
                }
                if state[target] == 0 {
                    state[target] = 1
                    path.append((target, 0, link))
                }
            }
        }
        return nil
    }

    /// `cut` must leave no loop, or the nodes on it are never reached.
    func heights(without cut: Set<Int>) -> [Int] {
        var waiting = entering.map { $0.filter { !cut.contains($0) }.count }
        var heights = [Int](repeating: 0, count: nodeCount)
        var ready = waiting.indices.filter { waiting[$0] == 0 }
        while let node = ready.popLast() {
            for link in leaving[node] where !cut.contains(link) {
                let target = links[link].to
                heights[target] = max(heights[target], heights[node] + 1)
                waiting[target] -= 1
                if waiting[target] == 0 { ready.append(target) }
            }
        }
        return heights
    }
}

/// The cut that leaves the fewest nodes without any cause, then has the fewest
/// links, then puts the effects highest; the earliest declared on a tie. Finding
/// it is NP-hard, so each tangle of loops gets a budget, past which the best cut
/// seen has to do. Must not depend on hashing order, which differs on every run.
private struct DefaultCut {
    let network: Network
    let kept: [Int]
    let effects: [Int]

    private static let budget = 2_000

    var links: [Int] {
        let given = Set(kept)
        let component = network.components(without: given)
        let tangles = Dictionary(grouping: component.indices, by: { component[$0] })
            .values.sorted { $0[0] < $1[0] }
            .filter { $0.count > 1 || network.anyLoop(without: given, inside: $0) != nil }
        // Heights need the other tangles cut too, so each starts from a stand-in.
        var cuts = tangles.map { standIn(for: $0, given: given) }
        for index in tangles.indices {
            let others = given.union(cuts.enumerated().filter { $0.offset != index }.flatMap { $0.element })
            cuts[index] = best(of: minimalCuts(of: tangles[index], given: given) + [cuts[index]], given: others)
        }
        return (kept + cuts.flatMap { $0 }).sorted()
    }

    private func standIn(for tangle: [Int], given: Set<Int>) -> [Int] {
        var cut: [Int] = []
        while let loop = network.anyLoop(without: given.union(cut), inside: tangle), let last = loop.last {
            cut.append(last)
        }
        return network.needed(among: cut.sorted(), given: given)
    }

    /// Every minimal cut breaks any one loop at one of its links, so branching
    /// over the links of a loop still whole reaches them all.
    private func minimalCuts(of tangle: [Int], given: Set<Int>) -> [[Int]] {
        var open: [[Int]] = [[]]
        var seen: Set<[Int]> = [[]]
        var found: [[Int]] = []
        var next = 0
        while next < open.count {
            let cut = open[next]
            next += 1
            guard let loop = network.anyLoop(without: given.union(cut), inside: tangle) else {
                if network.needed(among: cut, given: given).count == cut.count { found.append(cut) }
                continue
            }
            for link in loop {
                let larger = (cut + [link]).sorted()
                if open.count < Self.budget, seen.insert(larger).inserted { open.append(larger) }
            }
        }
        return found
    }

    private func best(of cuts: [[Int]], given: Set<Int>) -> [Int] {
        let costs = cuts.map { [uncaused(by: given.union($0)), $0.count] }
        guard let least = costs.min(by: { $0.lexicographicallyPrecedes($1) }) else { return [] }
        let tied = zip(cuts, costs).filter { $0.1 == least }.map { $0.0 }
        let ranked = tied.map { cut in
            let heights = network.heights(without: given.union(cut))
            return [-effects.reduce(0) { $0 + heights[$1] }] + cut
        }
        return ranked.min { $0.lexicographicallyPrecedes($1) }.map { Array($0.dropFirst()) } ?? []
    }

    private func uncaused(by cut: Set<Int>) -> Int {
        network.entering.filter { !$0.isEmpty && $0.allSatisfy { cut.contains($0) } }.count
    }
}
