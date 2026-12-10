import SwiftGraphviz
import VGraph

enum LabelWidths {
    static let groupLabelFontName = "VGraph group label"
    private static let graphvizSideMargin = 8.0

    static func width(of text: String, fontName: String, size: Double) -> Double? {
        if fontName == groupLabelFontName {
            return UppercaseLabelStyle.groupLabel.width(of: text)
                + 2 * (NodeStyleConstants.groupLabelInset.x - graphvizSideMargin)
        }
        return FontFamily(rawValue: fontName).map {
            TextSizeEstimator.estimateWidth(text: text, font: VFont(family: $0, size: size))
        }
    }
}

// Safe because it is only used on `graphvizLibQueue`.
nonisolated(unsafe) let measuringGVContext: GVGlobalContextPointer = {
    measureLabelWidth = LabelWidths.width(of:fontName:size:)
    return gblGVContext
}()
