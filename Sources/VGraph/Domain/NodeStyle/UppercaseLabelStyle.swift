public struct UppercaseLabelStyle: Sendable {
    public static let weight = FontWeight.semibold

    public let font: VFont
    public let letterSpacingEm: Double

    /// Holds for every group, whatever its own font.
    public static let groupLabel = UppercaseLabelStyle(font: VFont(family: .dmSans, size: 11), letterSpacingEm: 0.07)
    public static let typeBadge = UppercaseLabelStyle(font: VFont(family: .dmSans, size: 9), letterSpacingEm: 0.06)

    public static func typeLabel(font: VFont) -> UppercaseLabelStyle {
        UppercaseLabelStyle(font: font, letterSpacingEm: 0.07)
    }

    public func width(of text: String) -> Double {
        let upper = text.uppercased()
        return TextSizeEstimator.estimateWidth(text: upper, font: font, weight: Self.weight)
            + Double(upper.count) * font.size * letterSpacingEm
    }
}
