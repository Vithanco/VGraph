import Testing

@testable import VGraph

@Suite
struct TextWrappingTest {

    /// Every character is 0.6 wide.
    private static let unitFont = VFont(family: .courier, size: 1)

    @Test
    func splitTextIntoWords() {
        let text = "What should we do about this"
        let words = TextWrapping.splitText(text)

        #expect(words == ["What", "should", "we", "do", "about", "this"])
    }

    @Test
    func splitTextWithMultipleSpaces() {
        let text = "Hello    world   test"
        let words = TextWrapping.splitText(text)

        #expect(words == ["Hello", "world", "test"])
    }

    @Test
    func splitTextWithNewlines() {
        let text = "Hello\nworld\ntest"
        let words = TextWrapping.splitText(text)

        #expect(words == ["Hello", "world", "test"])
    }

    @Test
    func splitEmptyTextReturnsEmpty() {
        let text = ""
        let words = TextWrapping.splitText(text)

        #expect(words.isEmpty)
    }

    @Test
    func splitTextIntoOneLineReturnsSameText() {
        let text = "What should we do"
        let lines = TextWrapping.splitText(text, numberOfLines: 1, font: Self.unitFont)

        #expect(lines == ["What should we do"])
    }

    @Test
    func splitTextIntoTwoLines() {
        let lines = TextWrapping.splitText("What should we do about this important issue", numberOfLines: 2, font: Self.unitFont)

        #expect(lines == ["What should we do about", "this important issue"])
    }

    @Test(
        "Three lines are as even as the words allow",
        arguments: [
            (
                "What should we do about this important issue",
                ["What should we", "do about this", "important issue"]
            ),
            (
                "The quick brown fox jumps over the lazy dog",
                ["The quick brown", "fox jumps over", "the lazy dog"]
            ),
        ])
    func splitTextIntoThreeLines(text: String, expected: [String]) {
        #expect(TextWrapping.splitText(text, numberOfLines: 3, font: Self.unitFont) == expected)
    }

    @Test
    func splitTextWithMoreLinesThanWords() {
        let text = "Hello world"
        let lines = TextWrapping.splitText(text, numberOfLines: 5, font: Self.unitFont)

        // Should return one word per line (max 2 lines)
        #expect(lines.count == 2)
        #expect(lines == ["Hello", "world"])
    }

    @Test
    func splitEmptyTextReturnsEmptyArray() {
        let text = "   "
        let lines = TextWrapping.splitText(text, numberOfLines: 2, font: Self.unitFont)

        #expect(lines.isEmpty)
    }

    /// Two lines are the fewest that fit, but three give the smaller block:
    /// 15 characters × 3 lines against 23 × 2.
    @Test
    func findOptimalLineBreaksMinimizesArea() {
        let result = TextWrapping.findOptimalLineBreaks(
            "What should we do about this important issue",
            font: Self.unitFont,
            maxWidth: 15.0
        )

        #expect(result == ["What should we", "do about this", "important issue"])
    }

    @Test
    func findOptimalLineBreaksWithEmptyText() {
        let result = TextWrapping.findOptimalLineBreaks(
            "   ",
            font: Self.unitFont,
            maxWidth: 30.0
        )

        #expect(result.isEmpty)
    }

    @Test
    func findOptimalLineBreaksSingleWord() {
        let text = "Hello"
        let result = TextWrapping.findOptimalLineBreaks(
            text,
            font: Self.unitFont,
            maxWidth: 30.0
        )

        #expect(result == ["Hello"])
    }

    @Test
    func findOptimalLineBreaksWithMaxWidth() {
        let text = "It will improve performance lslkj alkj asl klsjhf ladf lkasjd faklsdj"
        let charWidth = 0.6
        let maxWidth = 30.0  // 50 characters per line: the 69-character text must wrap

        let result = TextWrapping.findOptimalLineBreaks(
            text,
            font: Self.unitFont,
            maxWidth: maxWidth
        )

        // All lines should respect the max width constraint
        for line in result {
            let lineWidth = Double(line.count) * charWidth
            #expect(lineWidth <= maxWidth, "Line '\(line)' exceeds max width: \(lineWidth) > \(maxWidth)")
        }

        // Should have multiple lines (not just 1)
        #expect(result.count > 1, "Text should wrap to multiple lines with width constraint")

        let rejoined = result.joined(separator: " ")
        #expect(TextWrapping.splitText(rejoined).count == TextWrapping.splitText(text).count)
    }

    // MARK: - Regression: silent label loss when a token overflows maxWidth

    @Test
    func slashSeparatedRunDoesNotEraseLabel() {
        let text = "Is separate ownership/deployment/security needed?"
        let result = TextWrapping.findOptimalLineBreaks(
            text,
            font: VFont(family: .courier, size: 18),
            maxWidth: 300.0
        )

        #expect(!result.isEmpty, "Label must not vanish when a long slash-joined token exists")
        let rejoined = result.joined(separator: "")
        #expect(rejoined.contains("ownership"))
        #expect(rejoined.contains("deployment"))
        #expect(rejoined.contains("security"))
        #expect(rejoined.contains("needed?"))
    }

    @Test
    func hyphenSeparatedRunDoesNotEraseLabel() {
        let text = "use-strict-mode-and-warnings-as-errors"
        let result = TextWrapping.findOptimalLineBreaks(
            text,
            font: VFont(family: .courier, size: 18),
            maxWidth: 100.0
        )

        #expect(!result.isEmpty, "Hyphen-joined token must not erase the label")
        #expect(result.count >= 2, "Should wrap across multiple lines")
    }

    @Test
    func slashWrappedTextRoundTripsWithoutInjectedSpaces() {
        // Concatenated (no separator) because each line is rendered on its own row;
        // joining with a space would inject characters not present in the original.
        let text = "ownership/deployment/security"
        let result = TextWrapping.findOptimalLineBreaks(
            text,
            font: VFont(family: .courier, size: 10 / 0.6),
            maxWidth: 120.0
        )

        let stitched = result.joined()
        #expect(stitched == text, "Got '\(stitched)', expected '\(text)'")
    }

    @Test
    func unbreakableSingleWordFallsBackInsteadOfDisappearing() {
        let text = "antidisestablishmentarianism"
        let result = TextWrapping.findOptimalLineBreaks(
            text,
            font: VFont(family: .courier, size: 10 / 0.6),
            maxWidth: 50.0
        )

        #expect(!result.isEmpty, "Safety net must keep the label visible")
        #expect(result.first == text, "Single token cannot be subdivided")
    }

    @Test
    func noLineIsLeftEmptyWhenShortWordsShareOne() {
        let result = TextWrapping.findOptimalLineBreaks(
            "on a framework design review sometimes",
            font: VFont(family: .courier, size: 1 / 0.6),
            maxWidth: 3.0
        )

        #expect(result == ["on a", "framework", "design", "review", "sometimes"])
    }

    /// Twelve characters each, and 13 average ones would fit.
    @Test(arguments: [("illicitly it", ["illicitly it"]), ("MAMMOGRAM MA", ["MAMMOGRAM", "MA"])])
    func aLineHoldsWhatItsLettersLeaveRoomFor(text: String, expected: [String]) {
        let result = TextWrapping.findOptimalLineBreaks(text, font: VFont(family: .dmSans, size: 10), maxWidth: 71)
        #expect(result == expected)
    }

    @Test
    func linesAreEvenedByTheirWidth() {
        let lines = TextWrapping.splitText("MMMM MMMM illi illi illi illi", numberOfLines: 2, font: VFont(family: .dmSans, size: 10))
        #expect(lines == ["MMMM MMMM", "illi illi illi illi"])
    }

    /// Two lines would be narrower than half, but a single line is also less than half as high.
    @Test(arguments: ["Idea one", "Liquid Water", "The Sun"])
    func shortLabelsStayOnOneLine(text: String) {
        let font = VFont(family: .dmSans, size: 13)
        let result = TextWrapping.findOptimalLineBreaks(text, font: font, maxWidth: 150)
        #expect(result == [text])
    }

    // MARK: - Text without spaces

    /// Ten full-width characters to a line.
    private static func wrapped(_ text: String) -> [String] {
        TextWrapping.findOptimalLineBreaks(text, font: VFont(family: .dmSans, size: 10), maxWidth: 100)
    }

    @Test(
        "Japanese and Chinese too wide for a line breaks into the fewest that hold it",
        arguments: [
            ("顧客満足度を向上させるための新しい取り組みについての検討資料", 3),
            ("客户满意度提升计划的详细讨论材料", 2),
        ])
    func unspacedTextBreaks(text: String, lineCount: Int) {
        let lines = Self.wrapped(text)
        #expect(lines.count == lineCount)
        #expect(lines.allSatisfy { $0.count <= 10 })
        #expect(lines.joined() == text)
    }

    @Test(
        "A word is not cut while the text fits by breaking at its spaces",
        arguments: [("お客様サポート", ["お客様サポート"]), ("お客様サポート 新規登録窓口", ["お客様サポート", "新規登録窓口"])])
    func wordsThatFitStayWhole(text: String, expected: [String]) {
        #expect(Self.wrapped(text) == expected)
    }

    @Test(
        "No line starts with closing punctuation, a small kana or a lengthening mark, or ends with an opening bracket",
        arguments: (1...12).flatMap { length in
            ["。", "」", "ー", "っ", ")", "「", "("].map { (String(repeating: "漢", count: length), $0) }
        })
    func punctuationStaysWithItsText(before: String, mark: String) {
        let text = before + mark + String(repeating: "字", count: 13 - before.count)
        let lines = Self.wrapped(text)
        #expect(lines.count > 1 && lines.joined() == text)
        if mark == "「" || mark == "(" {
            #expect(lines.allSatisfy { !$0.hasSuffix(mark) })
        } else {
            #expect(lines.allSatisfy { !$0.hasPrefix(mark) })
        }
    }

    @Test
    func koreanBreaksOnlyAtItsSpaces() {
        #expect(Self.wrapped("고객만족도향상을위한새로운 계획") == ["고객만족도향상을위한새로운", "계획"])
    }

    @Test
    func aLatinWordInsideJapaneseIsNotCut() {
        let lines = Self.wrapped("新しいWebSocketサーバーの設定方法について")
        #expect(lines.count > 1)
        #expect(lines.contains { $0.contains("WebSocket") })
    }
}
