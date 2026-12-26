// Outside Domain/ because the `svg` key promises the SVG renderer, which only
// the wiring may name.

import VGraph
import VGraphSVG

extension VGraphApplication where Ports.Renderer == VSVGRenderer<Ports.Logger> {
    /// `{"svg": "…", "quality": [{"part": "model", "severity": "warning", "message": "…"}]}`
    /// — the shape JavaScript callers read.
    public func renderGraphWrappedInJSON(_ input: String, view: String? = nil, darkMode: Bool = false) throws(VError)
        -> String
    {
        let result = try renderGraph(input, view: view, darkMode: darkMode)

        // Built by hand to avoid a Codable dependency (Embedded Swift).
        let qualityEntries = result.qualityReport.parts.flatMap { part, messages in
            messages.map { msg in
                "{\"part\":\"\(part.rawValue)\",\"severity\":\"\(msg.severity.rawValue)\",\"message\":\"\(escapeJSON(msg.message))\"}"
            }
        }
        let qualityArray = "[\(qualityEntries.joined(separator: ","))]"
        return "{\"svg\":\"\(escapeJSON(result.rendered))\",\"quality\":\(qualityArray)}"
    }
}
