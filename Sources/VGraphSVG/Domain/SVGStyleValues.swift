// The core's style values as SVG spells them.

import VGraph

extension DashPattern {
    /// `nil` for a solid line, which is drawn without one.
    var strokeDashArray: String? {
        isSolid ? nil : lengths.map { SVGBuilder.format($0) }.joined(separator: ",")
    }
}

extension FontFamily {
    /// A CSS font stack: DM Sans is a web font, so it falls back to fonts every
    /// viewer has while it loads or if it cannot.
    var svgName: String {
        switch self {
        case .dmSans: return "'DM Sans', Helvetica, sans-serif"
        default: return rawValue
        }
    }
}

extension VFont {
    var svgName: String { family.svgName }
}
