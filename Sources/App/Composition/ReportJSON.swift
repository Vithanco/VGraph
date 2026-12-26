import VGraph
import VGraphSVG

extension VGraphApplication where Ports.Renderer == VSVGRenderer<Ports.Logger> {
    /// `{"text": "…", "pictures": [{"name": "plan-1.svg", "svg": "…"}]}` where
    /// `pictures` is `plan`; `nil` leaves them out. The text refers to them by name.
    public func reportWrappedInJSON(_ name: String, of input: String, nodeTypes: [String] = [], reach: String? = nil, pictures: String?)
        throws(VError)
        -> String
    {
        let written = try report(name, of: input, nodeTypes: nodeTypes, reach: reach, pictureName: pictures.map { stem in { "\(stem)-\($0).svg" } })
        let drawn = written.pictures.map { "{\"name\":\"\(escapeJSON($0.name))\",\"svg\":\"\(escapeJSON($0.rendered))\"}" }
        return "{\"text\":\"\(escapeJSON(written.text))\",\"pictures\":[\(drawn.joined(separator: ","))]}"
    }
}
