extension Review {
    public var report: Report {
        let sections = [
            section("Still open", holding: [.open]),
            section("Accepted, not fixed yet", holding: [.accepted]),
            section("Needs another look", listing: outdated),
            section("Not reviewed yet", listing: neverReviewed),
            section("Settled", holding: [.answered, .dismissed]),
        ]
        return Report(title: "Review: \(title)", blocks: [.paragraph([.plain(summary)])] + sections.compactMap { $0 })
    }

    private var summary: String {
        let hunches = items.flatMap { $0.reservations.flatMap { $0.hunches } }
        let count = { (state: HunchState) in hunches.filter { $0.state == state }.count }
        return "Reviewed as they are now: \(items.filter { $0.state == .current }.count) of \(items.count) boxes and logical edges. "
            + "Open hunches: \(count(.open)). Accepted but not fixed yet: \(count(.accepted))."
    }

    private func section(_ title: String, holding states: Set<HunchState>) -> Report.Block? {
        let found = items.flatMap { item -> [Report.Block] in
            let reservations = item.reservations.compactMap { category, hunches -> Report.Entry? in
                let kept = hunches.filter { states.contains($0.state) }.map { Report.Entry([.plain(Self.line(for: $0))]) }
                return kept.isEmpty ? nil : Report.Entry([.plain(category)], kept)
            }
            return reservations.isEmpty ? [] : [.paragraph([.strong(item.name)]), .list(reservations)]
        }
        return found.isEmpty ? nil : .section(title, found)
    }

    private func section(_ title: String, listing entries: [Report.Entry]) -> Report.Block? {
        entries.isEmpty ? nil : .section(title, [.list(entries)])
    }

    private var outdated: [Report.Entry] {
        items.filter { $0.state == .outdated }.map { item in
            Report.Entry(
                [.strong(item.name)],
                [
                    Report.Entry([.plain("reviewed as: \(item.lastReviewed.asString)")]),
                    Report.Entry([.plain("now: \(item.today.asString)")]),
                ])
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
