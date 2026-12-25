import VGraph
import VGraphSVG

extension VGraphApplication where Ports.Renderer == VSVGRenderer<Ports.Logger> {
    /// `{"text": "…", "pictures": [{"name": "findings-1.svg", "svg": "…"}]}`; the
    /// text refers to its pictures by those names.
    public func reportJSON(_ name: String, of input: String, nodeTypes: [String] = [], reach: String? = nil) throws(VError) -> String {
        let written = try report(name, of: input, nodeTypes: nodeTypes, reach: reach) { "\(name)-\($0).svg" }
        let pictures = written.pictures.map { "{\"name\":\"\(escapeJSON($0.name))\",\"svg\":\"\(escapeJSON($0.rendered))\"}" }
        return "{\"text\":\"\(escapeJSON(written.text))\",\"pictures\":[\(pictures.joined(separator: ","))]}"
    }
}
