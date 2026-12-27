/// Leaves out kerning, which nearly always narrows text: the few pairs it spreads
/// (`/D`) gain at most 0.06 em, which any padding absorbs.
public struct TextSizeEstimator {

    public static func estimateWidth(text: String, font: VFont, weight: FontWeight = .regular) -> Double {
        Double(thousandthsOfEm(text, family: font.family, weight: weight)) * font.size / 1000
    }

    public static func estimateSize(lines: [String], font: VFont, weight: FontWeight = .regular) -> VSize {
        guard !lines.isEmpty else { return VSize.zero }

        let maxWidth = lines.map { estimateWidth(text: $0, font: font, weight: weight) }.max() ?? 0
        return VSize(width: maxWidth, height: height(lineCount: lines.count, font: font))
    }

    static func height(lineCount: Int, font: VFont) -> Double {
        Double(lineCount) * font.size * lineSpacing(lineCount: lineCount)
    }

    public static func lineHeight(lineCount: Int, font: VFont) -> Double {
        font.size * lineSpacing(lineCount: lineCount)
    }

    private static func lineSpacing(lineCount: Int) -> Double { lineCount == 1 ? 1.0 : 1.2 }

    /// Whole numbers, so that sums are exact and text breaks alike on every platform.
    static func thousandthsOfEm(_ text: String, family: FontFamily, weight: FontWeight = .regular) -> Int {
        let widths = family.glyphWidths(weight: weight)
        let average = family.averageWidth
        // Fast path for most labels.
        if text.utf8.allSatisfy({ (0x20...0x7E).contains($0) }) {
            guard let widths else { return text.utf8.count * average }
            return text.utf8.reduce(0) { $0 + Int(widths[Int($1) - 0x20]) }
        }
        return text.reduce(0) { total, character in
            guard let scalar = character.unicodeScalars.first else { return total }
            if character.unicodeScalars.dropFirst().contains(where: { FallbackWidths.makesEmoji($0) }) {
                return total + FallbackWidths.emoji
            }
            guard let widths, let index = GlyphWidths.index(of: scalar), widths[index] > 0 else {
                return total + (FallbackWidths.width(of: scalar) ?? average)
            }
            return total + Int(widths[index])
        }
    }
}
