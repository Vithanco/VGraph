// A theme-aware colour token: an explicit light + dark hex pair resolved to a
// concrete `VColor` at render time, once `darkMode` is known.

public struct SemanticColor: Hashable, Sendable {
    public let id: String
    public let lightHex: String
    public let darkHex: String

    public init(id: String, lightHex: String, darkHex: String) {
        self.id = id
        self.lightHex = lightHex
        self.darkHex = darkHex
    }

    public init(id: String, lightHex: String) {
        self.id = id
        self.lightHex = lightHex
        self.darkHex = ColorMath.darkHex(of: lightHex)
    }

    /// Dark mode is keyed on the light hex (style guide Rule 1): a chrome token's
    /// light hex keeps the token's dark hex, so a colour that went through a
    /// stored string still flips like the token it came from.
    public static func literal(lightHex: String) -> SemanticColor {
        let light = VColor(hexString: lightHex)
        let chromeDark = chrome.first { VColor(hexString: $0.lightHex) == light }?.darkHex
        return SemanticColor(id: "literal", lightHex: lightHex, darkHex: chromeDark ?? ColorMath.darkHex(of: lightHex))
    }

    public static func literal(_ color: VColor) -> SemanticColor {
        // Keep alpha: lifting via the alpha-less `hexString` would silently turn a
        // transparent colour opaque on round-trip (a group frame's clear fill would
        // render as solid black).
        SemanticColor.literal(lightHex: color.hexStringWithAlpha)
    }

    public func resolve(darkMode: Bool) -> VColor {
        VColor(hexString: darkMode ? darkHex : lightHex) ?? .black
    }

    /// Named to match the old `VColor.hexString`, so notation tests and assertion
    /// call sites kept compiling through the move to tokens.
    public var hexString: String { lightHex }

    // MARK: - Derivations

    public func darken(to factor: Double) -> SemanticColor {
        deriving("darken(\(factor))") { $0.darken(to: factor) }
    }

    /// `bwContrastColor`'s judgement without its answer, so a recolour can ask
    /// whether text still reads before deciding to overwrite it.
    public var isLight: Bool {
        resolve(darkMode: false).bwContrastColor == .black
    }

    public var bwContrastColor: SemanticColor {
        deriving("bwContrast") { $0.bwContrastColor }
    }

    /// The same change made to both themes' colours.
    private func deriving(_ derivation: String, _ change: (VColor) -> VColor) -> SemanticColor {
        SemanticColor(
            id: "\(id).\(derivation)",
            lightHex: change(resolve(darkMode: false)).hexString,
            darkHex: change(resolve(darkMode: true)).hexString)
    }
}

// MARK: - Structural tokens
//
// Pairs from §11 of the Vithanco Diagram Style Guide v2 (`CHROME_DARK`). Chrome
// keeps its dark hexes explicit rather than derived, so the design intent stays
// auditable 1:1 against the style guide.

extension SemanticColor {
    /// The canvas a diagram sits on (Rule 4: dark is `#0e0d0a`, not black). The
    /// SVG leaves it to the host, so the host must use this.
    public static let page = SemanticColor(id: "page", lightHex: "#faf9f6", darkHex: "#0e0d0a")
    public static let edge = SemanticColor(id: "edge", lightHex: "#b0a898", darkHex: "#6e6a60")
    public static let edgeBold = SemanticColor(id: "edge.bold", lightHex: "#5a564e", darkHex: "#a8a49a")
    public static let junctor = SemanticColor(id: "junctor", lightHex: "#303030", darkHex: "#e8e3db")
    /// The hole in an [[Edge end]] handle's ring. Canvas rather than a colour of
    /// its own: the ring reads as a hole in the diagram and takes its stroke from
    /// the edge it belongs to, so it cannot contradict the notation (ADR-0021).
    public static let edgeEndFill = SemanticColor(id: "edge.end.fill", lightHex: page.lightHex, darkHex: page.darkHex)

    // Text inside SVGs
    public static let ink = SemanticColor(id: "ink", lightHex: "#18160f", darkHex: "#ecebe5")
    public static let ink2 = SemanticColor(id: "ink.2", lightHex: "#5a564e", darkHex: "#a8a49a")

    public static let groupFill = SemanticColor(id: "group.fill", lightHex: "#f4f3f0", darkHex: "#1c1a16")
    public static let groupBorder = SemanticColor(id: "group.border", lightHex: "#909088", darkHex: "#7a766e")
    public static let groupText = SemanticColor(id: "group.text", lightHex: "#505048", darkHex: "#c8c4bc")

    public static let loopMarker = SemanticColor(id: "loop.marker", lightHex: "#808078", darkHex: "#a8a49a")
    /// The link a loop is drawn as closing at, and the rest of the loop (ADR-0042).
    public static let backLink = SemanticColor(id: "back.link", lightHex: "#7c3aed", darkHex: "#a78bfa")
    public static let loopTint = SemanticColor(id: "loop.tint", lightHex: "#b590f1", darkHex: "#7a66b3")

    /// An icon on a node type badge's coloured background. Dark mode brightens that
    /// background, and white on it falls below 3:1 for most types.
    public static let badgeIcon = SemanticColor(id: "badge.icon", lightHex: "#ffffff", darkHex: "#14120f")
    public static let watermark = SemanticColor(id: "watermark", lightHex: "#c8c4bc", darkHex: "#4a4842")

    /// The surface of a card, which dark mode keeps above the page rather than black.
    public static let card = SemanticColor(id: "card", lightHex: "#ffffff", darkHex: "#181612")

    // Rule 1: white and black are either theme-fixed or flipping, so each says which.
    public static let white = SemanticColor(id: "white", lightHex: "#ffffff", darkHex: "#ffffff")
    public static let black = SemanticColor(id: "black", lightHex: "#000000", darkHex: "#000000")
    public static let flippingBlack = SemanticColor(id: "black.flipping", lightHex: "#000000", darkHex: "#ffffff")
    public static let labelText = SemanticColor(id: "label.text", lightHex: "#000000", darkHex: "#ffffff")

    // Meta-node tokens: light hexes carried over from the inline literals that used
    // to sit in PredefinedStyles.swift, dark hexes derived.
    public static let annotationFill = SemanticColor(id: "annotation.fill", lightHex: "#fefce8")
    public static let annotationBorder = SemanticColor(id: "annotation.border", lightHex: "#b8980a")
    public static let annotationText = SemanticColor(id: "annotation.text", lightHex: "#4a3c08")
    public static let warningFill = SemanticColor(id: "warning.fill", lightHex: "#fff1f2")
    public static let warningBorder = SemanticColor(id: "warning.border", lightHex: "#c02838")
    public static let warningText = SemanticColor(id: "warning.text", lightHex: "#7a0810")
    public static let ghostPillFill = SemanticColor(id: "ghost.pill.fill", lightHex: "#eeece8", darkHex: "#262420")
    public static let ghostPillText = SemanticColor(id: "ghost.pill.text", lightHex: "#807870", darkHex: "#a8a49a")
    public static let foldedBadgeFill = SemanticColor(id: "folded.badge.fill", lightHex: "#909088", darkHex: "#7a766e")
    /// The link badge, in the same grey as the folded-group badge — it is the same
    /// visual language (a small chip clipped to a corner), for a different fact.
    public static let linkBadgeFill = SemanticColor(id: "link.badge.fill", lightHex: "#909088", darkHex: "#7a766e")

    /// The guide's `CHROME_DARK`. Junctor, page, card, watermark and the
    /// black/white tokens are not in it: the guide resolves them by token, not by hex.
    /// A notation colour whose dark is its own rather than derived belongs here too,
    /// or it loses that dark the first time it passes through a string.
    static let chrome: [SemanticColor] = [
        edge, edgeBold, ink2, groupFill, groupBorder, groupText, loopMarker, backLink, loopTint, ghostPillFill, ghostPillText,
        Notations.ConceptMap.conceptBorder, Notations.MindMap.topicFill,
    ]

    /// What the engine itself paints edges with, which a dark drawing turns dark.
    public static let edgePaints: [SemanticColor] = [backLink, loopTint] + BranchColors.palette.map { $0.line }
}

// MARK: - Serialisation
//
// A round-tripped colour comes back as a literal: it loses its semantic identity
// but keeps visual fidelity in both themes. Dark mode is keyed on the light hex
// (style guide Rule 1), so the light hex is enough — except for white and black,
// which are theme-fixed or flipping and must say which: they carry their dark hex.

extension SemanticColor {
    public var asString: String {
        let light = resolve(darkMode: false)
        let dark = resolve(darkMode: true)
        let isWhiteOrBlack = light == .white || light == .black
        guard isWhiteOrBlack, dark != SemanticColor.literal(light).resolve(darkMode: true) else {
            return light.asString
        }
        return "\(light.asString)/\(dark.asString)"
    }

    public static func fromString(_ string: String) throws(VError) -> SemanticColor {
        guard let slash = string.firstIndex(of: "/") else { return .literal(try VColor.fromString(string)) }
        let light = try VColor.fromString(String(string[..<slash]))
        let dark = try VColor.fromString(String(string[string.index(after: slash)...]))
        return SemanticColor(id: "literal", lightHex: light.hexStringWithAlpha, darkHex: dark.hexStringWithAlpha)
    }
}

extension SemanticColor: CustomStringConvertible {
    public var description: String {
        "\(id)(\(lightHex)/\(darkHex))"
    }
}
