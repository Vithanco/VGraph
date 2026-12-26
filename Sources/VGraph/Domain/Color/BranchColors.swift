/// The colours that tell the branches around a centre apart (Style Guide §03).
public struct BranchColors: Hashable, Sendable {
    public let fill: SemanticColor
    public let line: SemanticColor
    public let text: SemanticColor

    private init(_ name: String, fill: String, line: String, text: String) {
        self.fill = SemanticColor(id: "branch.\(name).fill", lightHex: fill)
        self.line = SemanticColor(id: "branch.\(name).line", lightHex: line)
        self.text = SemanticColor(id: "branch.\(name).text", lightHex: text)
    }

    public static let palette: [BranchColors] = [
        BranchColors("blue", fill: "#e8f0ff", line: "#2858d0", text: "#0a2878"),
        BranchColors("green", fill: "#ebfdf2", line: "#209858", text: "#0a5028"),
        BranchColors("purple", fill: "#f0ebff", line: "#7038d0", text: "#3a1878"),
        BranchColors("amber", fill: "#fff4e5", line: "#c87820", text: "#6a3c08"),
        BranchColors("red", fill: "#fdeef1", line: "#c83040", text: "#7a0818"),
        BranchColors("cyan", fill: "#d8f8f8", line: "#0898b8", text: "#044858"),
        BranchColors("olive", fill: "#fdf8de", line: "#9a8a18", text: "#504808"),
        BranchColors("magenta", fill: "#fdeaf8", line: "#b83898", text: "#680a50"),
    ]

    /// `number` counts from 1; past the end the palette starts again.
    static func branch(_ number: Int) -> BranchColors { palette[(number - 1) % palette.count] }

    static let innerLineWidth: Double = 3
    static let outerLineWidth: Double = 1.5
}
