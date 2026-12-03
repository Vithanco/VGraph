import Foundation
import Testing

@testable import VGraph

/// Where each `<text>` reading exactly `content` is drawn: its anchor point.
func drawnPositions(of content: String, in svg: String) -> [VPoint] {
    let pattern =
        #"<text transform="translate\(([-0-9.e]+),([-0-9.e]+)\)"[^>]*>"#
        + NSRegularExpression.escapedPattern(for: content) + "</text>"
    let regex = try! NSRegularExpression(pattern: pattern)
    return regex.matches(in: svg, range: NSRange(svg.startIndex..., in: svg)).compactMap { match in
        guard let x = Range(match.range(at: 1), in: svg).flatMap({ Double(svg[$0]) }),
            let y = Range(match.range(at: 2), in: svg).flatMap({ Double(svg[$0]) })
        else { return nil }
        return VPoint(x: x, y: y)
    }
}

func drawnPosition(of content: String, in svg: String) throws -> VPoint {
    try #require(drawnPositions(of: content, in: svg).first)
}

/// The ink of a one-character end label: centred on x, standing on the
/// baseline at y, as tall as DM Sans's capitals (0.7 em of 15px).
func signGlyphs(at baseline: VPoint) -> VRect {
    VRect(x: baseline.x - 4.5, y: baseline.y - 10.5, width: 9, height: 10.5)
}
