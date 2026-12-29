extension VGraph {
    func reviewReport(figures: Bool) throws(VError) -> Report {
        guard let review = Review(of: self) else { throw VError.notReviewable }
        return try review.report(drawn: figures ? try recordingStructure() : nil)
    }
}

extension Review {
    fileprivate func report(drawn: VGraph?) throws(VError) -> Report {
        let sections = [
            try section("Still open", holding: [.open], drawn: drawn),
            try section("Accepted, not fixed yet", holding: [.accepted], drawn: drawn),
            try section("Needs another look", outdated, drawn: drawn),
            neverReviewed.isEmpty ? nil : .section("Not reviewed yet", [.list(neverReviewed)]),
            try section("Settled", holding: [.answered, .dismissed], drawn: drawn),
        ]
        return Report(title: "Review: \(title)", blocks: [.paragraph([.plain(summary)])] + sections.compactMap { $0 })
    }

    private var summary: String {
        let hunches = items.flatMap { $0.reservations.flatMap { $0.hunches } }
        let count = { (state: HunchState) in hunches.filter { $0.state == state }.count }
        return "Reviewed as they are now: \(items.filter { $0.state == .current }.count) of \(items.count) boxes and logical edges. "
            + "Open hunches: \(count(.open)). Accepted but not fixed yet: \(count(.accepted))."
    }

    private func section(_ title: String, holding states: Set<HunchState>, drawn: VGraph?) throws(VError) -> Report.Block? {
        let found = items.map { item in
            let reservations = item.reservations.compactMap { category, hunches -> Report.Entry? in
                let kept = hunches.filter { states.contains($0.state) }.map { Report.Entry([.plain(Self.line(for: $0))]) }
                return kept.isEmpty ? nil : Report.Entry([.plain(category)], kept)
            }
            return (item: item, entries: reservations)
        }
        return try section(title, found.filter { !$0.entries.isEmpty }, drawn: drawn)
    }

    private func section(_ title: String, _ found: [(item: Item, entries: [Report.Entry])], drawn: VGraph?) throws(VError) -> Report.Block? {
        guard !found.isEmpty else { return nil }
        let blocks = try found.map { (item, entries) throws(VError) -> [Report.Block] in
            let figure = try drawn?.figure(of: item.target).map { [Report.Block.figure(Report.Figure(caption: item.name, graph: $0.graph))] }
            return [.paragraph([.strong(item.name)])] + (figure ?? []) + [.list(entries)]
        }
        return .section(title, blocks.flatMap { $0 })
    }

    private var outdated: [(item: Item, entries: [Report.Entry])] {
        items.filter { $0.state == .outdated }.map { item in
            (
                item: item,
                entries: [
                    Report.Entry([.plain("reviewed as: \(item.lastReviewed.asString)")]),
                    Report.Entry([.plain("now: \(item.today.asString)")]),
                ]
            )
        }
    }

    private var neverReviewed: [Report.Entry] {
        items.filter { $0.state == .never }.map { Report.Entry([.plain($0.name)]) }
    }

    private static func line(for hunch: Hunch) -> String {
        let text = hunch.text.map { "\(hunch.state.rawValue): \($0)" } ?? "\(hunch.state.rawValue), without saying what"
        return text + (hunch.answer.map { " — because: \($0)" } ?? "")
    }
}
