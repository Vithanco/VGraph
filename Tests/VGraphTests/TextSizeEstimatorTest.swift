import Testing

@testable import VGraph

@Suite
struct TextSizeEstimatorTest {

    @Test
    func estimateWidthBasicCalculation() {
        let font = VFont(family: .helvetica, size: 12)
        let width = TextSizeEstimator.estimateWidth(text: "Hello", font: font)

        // H 0.723 + e 0.557 + l 0.223 + l 0.223 + o 0.557 em, each rounded up to 0.001
        #expect(abs(width - 12 * 2.283) < 1e-9)
    }

    @Test
    func estimateMultiLineSize() {
        let font = VFont(family: .helvetica, size: 12)
        let size = TextSizeEstimator.estimateSize(lines: ["Hi", "World", "Test"], font: font)

        #expect(size.width == TextSizeEstimator.estimateWidth(text: "World", font: font))
        #expect(abs(size.height - 43.2) < 1e-9)
    }

    @Test
    func estimateEmptyLinesReturnsZero() {
        let font = VFont(family: .helvetica, size: 12)
        let size = TextSizeEstimator.estimateSize(lines: [], font: font)

        #expect(size.width == 0)
        #expect(size.height == 0)
    }

    @Test
    func monospaceVsProportionalFonts() {
        let courier = VFont(family: .courier, size: 12)
        let helvetica = VFont(family: .helvetica, size: 12)
        let text = "iii"

        let courierWidth = TextSizeEstimator.estimateWidth(text: text, font: courier)
        let helveticaWidth = TextSizeEstimator.estimateWidth(text: text, font: helvetica)

        #expect(courierWidth > helveticaWidth)
    }

    @Test
    func singleLineVsMultiLineHeight() {
        let font = VFont(family: .helvetica, size: 12)

        // Single line should use tight spacing (1.0x)
        let singleLine = ["Hello"]
        let singleSize = TextSizeEstimator.estimateSize(lines: singleLine, font: font)
        #expect(singleSize.height == font.size * 1.0, "Single line should use 1.0x multiplier")

        // Multi-line should use normal spacing (1.2x)
        let multiLine = ["Hello", "World"]
        let multiSize = TextSizeEstimator.estimateSize(lines: multiLine, font: font)
        #expect(multiSize.height == Double(multiLine.count) * font.size * 1.2, "Multi-line should use 1.2x multiplier")

        // Single line should be shorter than multi-line per line
        #expect(singleSize.height < multiSize.height / 2.0, "Single line should be more compact")
    }

    @Test
    func widthFollowsTheLettersNotTheirNumber() {
        let font = VFont(family: .dmSans, size: 13)
        #expect(
            TextSizeEstimator.estimateWidth(text: "Teams communicate", font: font)
                > TextSizeEstimator.estimateWidth(text: "skills insufficient", font: font))
    }

    @Test
    func heavierTextIsWider() {
        let font = VFont(family: .dmSans, size: 11)
        let widths = [FontWeight.regular, .medium, .semibold, .bold].map {
            TextSizeEstimator.estimateWidth(text: "MANAGEMENT", font: font, weight: $0)
        }
        #expect(zip(widths, widths.dropFirst()).allSatisfy { $0 < $1 })
    }

    @Test(
        "An accented letter is as wide however it is encoded",
        arguments: FontFamily.allCases)
    func accentsAddNoWidth(family: FontFamily) {
        let font = VFont(family: family, size: 12)
        #expect(
            TextSizeEstimator.estimateWidth(text: "e\u{301}", font: font)
                == TextSizeEstimator.estimateWidth(text: "\u{E9}", font: font))
    }

    /// What a browser drew on macOS in the fonts it falls back to, emoji at their widest (10pt and 14pt).
    @Test(
        "Characters outside the table get the room they are drawn in",
        arguments: [
            ("日本語", 3.0), ("→", 1.0), ("★", 1.0), ("①", 1.0), ("✓", 0.76),
            ("🚀", 1.3), ("✅", 1.3), ("⭐", 1.3), ("⌚", 1.3),
            ("⚠\u{FE0F}", 1.3), ("©\u{FE0F}", 1.3), ("1\u{FE0F}\u{20E3}", 1.3),
            ("👍🏽", 1.3), ("🇩🇪", 1.3), ("👨‍👩‍👧‍👦", 1.3),
        ])
    func charactersOutsideTheTable(text: String, drawn: Double) {
        for family in FontFamily.allCases {
            let width = TextSizeEstimator.estimateWidth(text: text, font: VFont(family: family, size: 1))
            #expect(width >= drawn && width <= drawn + 0.3, "\(family.rawValue)")
        }
    }

    @Test
    func aLetterWithoutAKnownWidthCountsAsAnAverageOne() {
        let font = VFont(family: .dmSans, size: 10)
        #expect(abs(TextSizeEstimator.estimateWidth(text: "Жи", font: font) - 10.8) < 1e-9)
    }
}

#if canImport(CoreText)
    import CoreText
    import Foundation

    @Suite("Text widths against the bundled DM Sans")
    struct BundledFontWidthTests {

        private static func bundled(_ file: String) throws -> CTFont {
            let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
                .deletingLastPathComponent()
            let url = repo.appendingPathComponent("fonts/\(file).ttf")
            let descriptors = try #require(CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor])
            return CTFontCreateWithFontDescriptor(try #require(descriptors.first), 1000, nil)
        }

        private static func drawnWidth(_ text: String, in font: CTFont) -> Double {
            let key = NSAttributedString.Key(kCTFontAttributeName as String)
            return CTLineGetTypographicBounds(
                CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [key: font])), nil, nil, nil)
        }

        /// Goes red when `fonts/` is rebuilt and the widths are not: run `just font-widths`.
        @Test(arguments: [("DMSans-400", FontWeight.regular), ("DMSans-500", .medium), ("DMSans-600", .semibold), ("DMSans-700", .bold)])
        func everyBundledCharacterHasItsOwnWidth(file: String, weight: FontWeight) throws {
            let font = try Self.bundled(file)
            let characters = CTFontCopyCharacterSet(font) as CharacterSet
            let covered = (0x20...0xFFFF).compactMap { Unicode.Scalar($0) }.filter {
                characters.contains($0) && !Character($0).isNewline
            }
            try #require(covered.count > 150)
            let wrong = covered.filter { scalar in
                let text = String(Character(scalar))
                let width = TextSizeEstimator.estimateWidth(text: text, font: VFont(family: .dmSans, size: 1000), weight: weight)
                return !(0..<1.001).contains(width - Self.drawnWidth(text, in: font))
            }
            #expect(wrong.isEmpty)
        }

        @Test(
            "A label gets all the room it is drawn in, and at most 2% more",
            arguments: [
                "management", "skills insufficient", "Teams communicate", "Team autonomy",
                "Customer Satisfaction Initiative", "for internal calls",
            ])
        func labelsFitTheirRoom(text: String) throws {
            let drawn = Self.drawnWidth(text, in: try Self.bundled("DMSans-400"))
            let width = TextSizeEstimator.estimateWidth(text: text, font: VFont(family: .dmSans, size: 1000))
            #expect(width >= drawn && width <= drawn * 1.02)
        }
    }
#endif
