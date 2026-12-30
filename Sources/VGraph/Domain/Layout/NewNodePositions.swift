// Where a node goes that has no position yet: ADR-0049.

extension VGraph {
    /// Every node gets a position, those that have one keep it, and the same
    /// document always gives the same ones. The nodes' sizes must be known.
    public func positioningNewNodes() throws(VError) -> VGraph {
        var spots = Spots(in: self)
        var waiting = inDeclarationOrder(nodes.filter { position(of: $0) == nil })
        var found: [Node: VPoint] = [:]
        while !waiting.isEmpty {
            // One that hangs on something already there has a better start than one that waits for its parent.
            let index = waiting.firstIndex { spots.touches($0) } ?? 0
            let node = waiting.remove(at: index)
            found[node] = spots.take(for: node)
        }
        return try positioning(found)
    }
}

private struct Spots {
    /// What stays free between two nodes, and between a node and the one it hangs on.
    private static let between = 18.0
    private static let ahead = 44.0
    private static let besideLines = 6.0
    private static let step = 20.0
    /// How far from the best start the search goes, in steps.
    private static let reach = 120

    private let graph: VGraph
    private let sizes: [Node: VSize]
    private let direction: LayoutDirection
    private let edges: [Edge]
    private var boxes: [Node: VRect]

    init(in graph: VGraph) {
        self.graph = graph
        sizes = graph.nodes.reduce(into: [:]) { sizes, node in
            sizes[node] = (try? graph.get(node: node, attribute: Attributes.Node.layoutedSize)) ?? .zero
        }
        direction = (try? graph.get(attribute: Attributes.Group.layoutDirection)) ?? .topToBottom
        edges = graph.inDeclarationOrder(graph.edges.filter { $0.from != $0.to })
        boxes = graph.nodes.reduce(into: [:]) { boxes, node in boxes[node] = graph.boxAtPosition(of: node) }
    }

    func touches(_ node: Node) -> Bool {
        edges.contains { $0.from == node && boxes[$0.to] != nil || $0.to == node && boxes[$0.from] != nil }
    }

    mutating func take(for node: Node) -> VPoint {
        let size = sizes[node] ?? .zero
        let corner = corner(for: node, size: size).inWholePoints
        boxes[node] = VRect(origin: corner, size: size)
        return corner
    }

    private func corner(for node: Node, size: VSize) -> VPoint {
        guard let everything = VRect(around: Array(boxes.values)) else { return .zero }
        let start = start(for: node, size: size, below: everything)
        let turn = start.turn
        let surroundings = Surroundings(of: node, in: graph, boxes: boxes, edges: edges, turn: turn)
        let first = turn.rect(start.box)
        for crossing in [false, true] {
            if let free = Self.nearest(to: first, notBefore: start.notBefore, isFree: { surroundings.leaves(room: $0, crossing: crossing) }) {
                return turn.rect(free).origin
            }
        }
        return VPoint(x: everything.minX, y: everything.maxY + Self.ahead)
    }

    // MARK: - Where to start looking

    private struct Start {
        let box: VRect
        let turn: Turn
        /// How early, in the reading direction, the node may stand.
        var notBefore = -Double.infinity
    }

    private func start(for node: Node, size: VSize, below everything: VRect) -> Start {
        let before = edges.filter { $0.to == node }.map { $0.from }.filter { boxes[$0] != nil }
        let after = edges.filter { $0.from == node }.map { $0.to }.filter { boxes[$0] != nil }
        let group = graph.group(of: node).flatMap { $0 == .root ? nil : $0 }
        let neighbour = before.first ?? after.first

        if let group, neighbour.map({ graph.group(of: $0) != group }) ?? true, let held = held(by: group) {
            let below = VPoint(x: held.minX, y: held.maxY + Self.between)
            return Start(box: VRect(origin: below, size: size), turn: Turn(.topToBottom))
        }
        if let from = before.first.flatMap({ boxes[$0] }), let to = after.first.flatMap({ boxes[$0] }) {
            return Start(box: VRect(center: (from.center + to.center) * 0.5, size: size), turn: turn(at: before[0]))
        }
        if let parent = before.first { return start(size: size, from: parent, turn: turn(at: parent), siblings: { $0.from == parent ? $0.to : nil }) }
        if let child = after.first {
            return start(size: size, from: child, turn: turn(at: child).back, siblings: { $0.to == child ? $0.from : nil })
        }
        return Start(
            box: VRect(origin: VPoint(x: everything.minX, y: everything.maxY + Self.ahead), size: size), turn: Turn(.topToBottom),
            notBefore: everything.maxY + Self.between)
    }

    /// Ahead of `anchor`, in the row its neighbours there already make.
    private func start(size: VSize, from anchor: Node, turn: Turn, siblings: (Edge) -> Node?) -> Start {
        let anchored = turn.rect(boxes[anchor] ?? .zero)
        let row = edges.compactMap(siblings).compactMap { boxes[$0] }.map { turn.rect($0).minY }
            .filter { $0 >= anchored.maxY + Self.between }.min()
        let turned = turn.size(size)
        let box = VRect(
            origin: VPoint(x: anchored.midX - turned.width / 2, y: row ?? anchored.maxY + Self.ahead), size: turned)
        return Start(box: turn.rect(box), turn: turn, notBefore: anchored.maxY + Self.between)
    }

    private func held(by group: Group) -> VRect? {
        VRect(around: ((try? graph.allContent(of: group).nodes) ?? []).compactMap { boxes[$0] })
    }

    private func turn(at node: Node) -> Turn {
        switch direction {
        case .bothSides, .radial:
            guard let box = boxes[node],
                let parent = edges.first(where: { $0.to == node && boxes[$0.from] != nil }).flatMap({ boxes[$0.from] })
            else { return Turn(.leftToRight) }
            let away = box.center - parent.center
            if direction == .radial, abs(away.y) > abs(away.x) { return Turn(away.y < 0 ? .bottomToTop : .topToBottom) }
            return Turn(away.x < 0 ? .rightToLeft : .leftToRight)
        case .topToBottom, .bottomToTop, .leftToRight, .rightToLeft: return Turn(direction)
        }
    }

    // MARK: - Looking

    /// Staying in the row counts for more than staying close.
    private static func nearest(to start: VRect, notBefore: Double, isFree: (VRect) -> Bool) -> VRect? {
        let rowsCount = 3
        for distance in 0...reach {
            for rows in 0...(distance / rowsCount) {
                let columns = distance - rows * rowsCount
                for (x, y) in [(columns, rows), (-columns, rows), (columns, -rows), (-columns, -rows)] {
                    let box = start.moved(by: VPoint(x: Double(x) * step, y: Double(y) * step))
                    guard box.minY >= notBefore, isFree(box) else { continue }
                    return closingUp(box, to: start, isFree: isFree)
                }
            }
        }
        return nil
    }

    /// The search goes in steps; this takes back what the last one gave away.
    private static func closingUp(_ box: VRect, to start: VRect, isFree: (VRect) -> Bool) -> VRect {
        let back = box.minX > start.minX ? -1.0 : box.minX < start.minX ? 1.0 : 0
        guard back != 0 else { return box }
        return (1...Int(step)).map { box.moved(by: VPoint(x: back * Double($0), y: 0)) }.prefix { isFree($0) }.last ?? box
    }

    /// What is around the node, turned so that reading runs down.
    private struct Surroundings {
        private let nodes: [VRect]
        private let lines: [Line]
        private let foreignFrames: [VRect]
        private let ownFrames: [(frame: VRect, others: [VRect])]
        private let neighbours: [(center: VPoint, others: [VRect])]

        init(of node: Node, in graph: VGraph, boxes: [Node: VRect], edges: [Edge], turn: Turn) {
            let turned = boxes.mapValues { turn.rect($0) }
            nodes = Array(turned.values)
            lines = edges.compactMap { edge in
                guard let from = turned[edge.from], let to = turned[edge.to] else { return nil }
                return Line(from: from.center, to: to.center)
            }
            let frames = graph.groupFrames(around: boxes).mapValues { turn.rect($0) }
            let own = Set(graph.groupAncestry(from: graph.group(of: node)))
            foreignFrames = frames.filter { !own.contains($0.key) }.map { $0.value }
            ownFrames = frames.filter { own.contains($0.key) }.map { group, frame in
                let members = Set((try? graph.allContent(of: group).nodes) ?? [])
                return (frame, turned.filter { !members.contains($0.key) && !$0.value.intersects(frame) }.map { $0.value })
            }
            let ends = edges.compactMap { $0.from == node ? $0.to : $0.to == node ? $0.from : nil }
            neighbours = ends.compactMap { end in
                turned[end].map { box in (box.center, turned.filter { $0.key != end }.map { $0.value }) }
            }
        }

        /// `crossing`: whether the node's own lines may run across other nodes.
        func leaves(room box: VRect, crossing: Bool) -> Bool {
            let wide = box.grown(by: between)
            return !nodes.contains { $0.intersects(wide) } && !foreignFrames.contains { $0.intersects(wide) }
                && !lines.contains { $0.crosses(box.grown(by: besideLines)) }
                && !ownFrames.contains { own in
                    let grown = own.frame.union(wide)
                    return own.others.contains { $0.intersects(grown) }
                }
                && (crossing
                    || !neighbours.contains { neighbour in
                        let line = Line(from: box.center, to: neighbour.center)
                        return neighbour.others.contains { line.crosses($0) }
                    })
        }
    }
}

/// Turns the picture so that reading runs down, and back again: each turn undoes itself.
private struct Turn {
    private let swaps: Bool
    private let flips: Bool

    init(_ direction: LayoutDirection) {
        switch direction {
        case .topToBottom: (swaps, flips) = (false, false)
        case .bottomToTop: (swaps, flips) = (false, true)
        case .leftToRight, .bothSides, .radial: (swaps, flips) = (true, false)
        case .rightToLeft: (swaps, flips) = (true, true)
        }
    }

    private init(swaps: Bool, flips: Bool) {
        self.swaps = swaps
        self.flips = flips
    }

    var back: Turn { Turn(swaps: swaps, flips: !flips) }

    func size(_ size: VSize) -> VSize { swaps ? VSize(width: size.height, height: size.width) : size }

    func rect(_ rect: VRect) -> VRect { VRect(center: point(rect.center), size: size(rect.size)) }

    private func point(_ point: VPoint) -> VPoint {
        let sign = flips ? -1.0 : 1.0
        return swaps ? VPoint(x: sign * point.y, y: sign * point.x) : VPoint(x: point.x, y: sign * point.y)
    }
}

private struct Line {
    let from: VPoint
    let to: VPoint

    func crosses(_ box: VRect) -> Bool { box.isCrossed(from: from, to: to) }
}
