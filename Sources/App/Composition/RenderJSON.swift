// Outside Domain/ because the `svg` key promises an SVG renderer, which only the
// wiring knows it has. The key itself is a wire contract: the plugins, the
// website and the MCP host read it.

import VGraph
import VGraphSVG

extension VGraphApplication where Ports.Renderer.Drawing == VSVGNode {
    /// `{"svg": "…", "quality": [{"severity": "warning", "message": "…"}]}` — the shape
    /// JavaScript callers read.
    public func renderGraphJSON(_ input: String, view: String? = nil, darkMode: Bool = false) throws(VError)
        -> String
    {
        let result = try renderGraph(input, view: view, darkMode: darkMode)

        // Built by hand to avoid a Codable dependency (Embedded Swift).
        let qualityEntries = result.qualityReport.messages.map { msg in
            "{\"severity\":\"\(msg.severity.rawValue)\",\"message\":\"\(escapeJSON(msg.message))\"}"
        }
        let qualityArray = "[\(qualityEntries.joined(separator: ","))]"
        return "{\"svg\":\"\(escapeJSON(result.rendered))\",\"quality\":\(qualityArray)}"
    }
}
