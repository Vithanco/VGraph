import GraphvizBridge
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

/// Graphviz's `gvtextlayout_engine_s`, a struct of this one function. Its header
/// is not among the bundled ones.
private typealias TextLayoutEngine =
    @convention(c) (
        UnsafeMutablePointer<textspan_t>?, UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?
    ) -> Bool

private func layOutText(
    span: UnsafeMutablePointer<textspan_t>?, fontPath _: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?
) -> Bool {
    guard let span, let text = span.pointee.str, let font = span.pointee.font, let name = font.pointee.name,
        let width = LabelWidths.width(
            of: String(cString: text), fontName: String(cString: name), size: font.pointee.size)
    else { return false }
    let graphvizLineSpacing = 1.2
    span.pointee.size = pointf(x: width, y: font.pointee.size * graphvizLineSpacing)
    return true
}

// Safe because it is only used on `graphvizLibQueue`.
nonisolated(unsafe) let measuringGVContext: GVGlobalContextPointer = {
    let engine = UnsafeMutablePointer<TextLayoutEngine>.allocate(capacity: 1)
    engine.initialize(to: layOutText)
    gblGVContext.pointee.textlayout.engine = OpaquePointer(engine)
    return gblGVContext
}()
