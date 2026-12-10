// Platform-specific imports for math functions (sqrt, floor)
#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#elseif canImport(Musl)
    import Musl
#elseif canImport(WASILibc)
    import WASILibc
#endif

/// Platform-independent text wrapping algorithms
/// Uses the "least raggedness" algorithm to distribute words evenly across lines
public struct TextWrapping {

    public static func splitText(_ text: String) -> [String] {
        return text.split(
            maxSplits: 1000,
            omittingEmptySubsequences: true,
            whereSeparator: { $0 == " " || $0 == "\n" }
        ).map { String($0) }
    }

    /// Tokenize for line-wrapping. Like `splitText(_:)`, but additionally introduces
    /// *soft breaks* after `/` and `-` (the break character stays attached to the left
    /// token). `softBreakBefore[i] == true` means token `i` follows a soft break — no
    /// space should be rendered there when joining.
    static func tokenizeForWrapping(_ text: String) -> (tokens: [String], softBreakBefore: [Bool]) {
        var tokens: [String] = []
        var softBreakBefore: [Bool] = []

        for chunk in splitText(text) {
            var current = ""
            var firstSubToken = true
            for character in chunk {
                current.append(character)
                if character == "/" || character == "-" {
                    tokens.append(current)
                    softBreakBefore.append(!firstSubToken)
                    current = ""
                    firstSubToken = false
                }
            }
            if !current.isEmpty {
                tokens.append(current)
                softBreakBefore.append(!firstSubToken)
            }
        }

        return (tokens, softBreakBefore)
    }

    private static func cutUnspaced(_ word: String) -> [String] {
        word.reduce(into: [String]()) { pieces, character in
            if let last = pieces.last?.last, !mayBreak(between: last, and: character) {
                pieces[pieces.count - 1].append(character)
            } else {
                pieces.append(String(character))
            }
        }
    }

    private static func mayBreak(between last: Character, and next: Character) -> Bool {
        (isUnspaced(last) || isUnspaced(next)) && !neverEndsALine.contains(last) && !neverStartsALine.contains(next)
    }

    /// Kana, Han characters and their punctuation.
    private static func isUnspaced(_ character: Character) -> Bool {
        switch character.unicodeScalars.first?.value ?? 0 {
        case 0x3000...0x30FF, 0x31F0...0x31FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0xFF00...0xFF9F,
            0x20000...0x3FFFF:
            return true
        default: return false
        }
    }

    private static let neverEndsALine: Set<Character> = Set("（〔［｛〈《「『【([{“‘")
    private static let neverStartsALine: Set<Character> = Set(
        "、。，．・：；？！ー〜～…‥）〕］｝〉》」』】々ゝゞヽヾぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶ)]},.!?:;%”’")

    /// Measured once, because many ways of breaking are tried.
    private struct MeasuredWords {
        let words: [String]
        let gaps: [Int]
        let ends: [Int]
        let hasCutWords: Bool

        init(_ text: String, family: FontFamily, maxWidth: Double = .infinity) {
            let (tokens, softBreaks) = TextWrapping.tokenizeForWrapping(text)
            let space = TextSizeEstimator.thousandthsOfEm(" ", family: family)
            var words: [String] = []
            var gaps: [Int] = []
            var ends = [0]
            func append(_ word: String, width: Int, softBreak: Bool) {
                let gap = words.isEmpty || softBreak ? 0 : space
                words.append(word)
                gaps.append(gap)
                ends.append(ends[ends.count - 1] + gap + width)
            }
            for (token, softBreak) in zip(tokens, softBreaks) {
                let width = TextSizeEstimator.thousandthsOfEm(token, family: family)
                guard Double(width) > maxWidth else {
                    append(token, width: width, softBreak: softBreak)
                    continue
                }
                for (index, piece) in TextWrapping.cutUnspaced(token).enumerated() {
                    append(
                        piece, width: TextSizeEstimator.thousandthsOfEm(piece, family: family),
                        softBreak: index > 0 || softBreak)
                }
            }
            hasCutWords = words.count > tokens.count
            (self.words, self.gaps, self.ends) = (words, gaps, ends)
        }

        func width(_ line: Range<Int>) -> Int {
            ends[line.upperBound] - ends[line.lowerBound] - gaps[line.lowerBound]
        }

        func text(_ line: Range<Int>) -> String {
            line.map { $0 == line.lowerBound || gaps[$0] == 0 ? words[$0] : " " + words[$0] }.joined()
        }

        func fewestLines(within maxWidth: Double) -> Int {
            words.indices.reduce((count: 1, start: 0)) { lines, word in
                word > lines.start && Double(width(lines.start..<word + 1)) > maxWidth
                    ? (lines.count + 1, word) : lines
            }.count
        }

        /// Algorithm from: https://stackoverflow.com/questions/5059956/algorithm-to-divide-text-into-3-evenly-sized-groups
        func evenLines(_ numberOfLines: Int) -> [Range<Int>] {
            let lineCount = min(numberOfLines, words.count)
            let space = gaps.max() ?? 0
            let idealWidth = Double(ends[words.count] - (lineCount - 1) * space) / Double(lineCount)

            func cost(_ line: Range<Int>) -> Double {
                let remaining = idealWidth - Double(width(line))
                return remaining * remaining
            }

            // best[lines][end]: the cheapest way to put words[0..<end] on that many lines.
            typealias Split = (cost: Double, lastLineStart: Int)
            let noLines: [Split] = [(0, -1)] + words.map { _ in (Double.infinity, -1) }
            let best = (0..<lineCount).reduce(into: [noLines]) { table, previousLines in
                let previous = table[previousLines]
                table.append((0...words.count).map { end in cheapestSplit(endingAt: end, after: previous) })
            }

            func cheapestSplit(endingAt end: Int, after previous: [Split]) -> Split {
                guard end > 0 else { return (previous[0].cost + cost(0..<0), 0) }
                var cheapest: Split = (.infinity, 0)
                for start in (0..<end).reversed() {
                    let lineCost = cost(start..<end)
                    // Starting earlier only makes a line wider than its share wider still.
                    if lineCost > cheapest.cost && Double(width(start..<end)) > idealWidth { break }
                    let candidate = previous[start].cost + lineCost
                    if candidate <= cheapest.cost { cheapest = (candidate, start) }
                }
                return cheapest
            }

            var lines: [Range<Int>] = []
            var end = words.count
            for line in (1...lineCount).reversed() {
                let start = best[line][end].lastLineStart
                if start < end { lines.append(start..<end) }
                end = start
            }
            return lines.reversed()
        }
    }

    static func splitText(_ text: String, numberOfLines: Int, font: VFont) -> [String] {
        assert(numberOfLines > 0)
        let measured = MeasuredWords(text, family: font.family)
        guard !measured.words.isEmpty else { return [] }
        return measured.evenLines(numberOfLines).map { measured.text($0) }
    }

    public static func findOptimalLineBreaks(_ text: String, font: VFont, maxWidth: Double) -> [String] {
        let maxWidth = maxWidth / font.size * 1000
        let measured = MeasuredWords(text, family: font.family, maxWidth: maxWidth)
        let wordCount = measured.words.count
        guard wordCount > 0 else { return [] }

        let minLinesForWidth = measured.fewestLines(within: maxWidth)

        let approxLines = Int(floor(sqrt(Double(wordCount))))
        let minLines = measured.hasCutWords ? minLinesForWidth : max(minLinesForWidth, approxLines - 3)
        let maxLines = max(minLines, approxLines + 5)

        func width(of lines: [Range<Int>]) -> Int { lines.map { measured.width($0) }.max() ?? 0 }
        func fits(_ lines: [Range<Int>]) -> Bool { Double(width(of: lines)) <= maxWidth }
        func area(of lines: [Range<Int>]) -> Double {
            Double(width(of: lines)) * TextSizeEstimator.height(lineCount: lines.count, font: font)
        }

        let candidates = (minLines...min(maxLines, wordCount)).lazy.map { measured.evenLines($0) }
        // Every further line of cut text risks breaking another word.
        let best =
            measured.hasCutWords
            ? candidates.first { fits($0) }
            : candidates.filter { fits($0) }.min { area(of: $0) < area(of: $1) }

        return (best ?? measured.evenLines(minLinesForWidth)).map { measured.text($0) }
    }
}
