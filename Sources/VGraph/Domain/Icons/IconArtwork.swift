/// Monochrome by design: `iconColor:` fills the icon at the point of use, so
/// artwork carrying colours of its own would make that attribute a lie (ADR-0022).
public struct IconArtwork: VProtocol {
    public let minX: Double
    public let minY: Double
    public let width: Double
    public let height: Double
    public let path: String

    public init(minX: Double = 0, minY: Double = 0, width: Double, height: Double, path: String) {
        self.minX = minX
        self.minY = minY
        self.width = width
        self.height = height
        self.path = path
    }

    /// `"`, `<` and `&` are absent, so a document cannot express them at all —
    /// a lock at the boundary rather than one every output path has to remember.
    private static let pathCharacters: Set<Character> = Set(
        "MmLlHhVvCcSsQqTtAaZz0123456789.,+-eE \t\n\r")

    /// Twice the largest built-in and change.
    public static let maxPathLength = 4096

    /// The one place the rules live, so anything else producing artwork is held
    /// to what a document is held to.
    public static func make(minX: Double, minY: Double, width: Double, height: Double, path: String) -> IconArtwork? {
        guard [minX, minY, width, height].allSatisfy({ $0.isFinite }), width > 0, height > 0 else { return nil }

        let trimmed = path.trimmingCharacters(in: " \t\n\r")
        guard !trimmed.isEmpty, trimmed.count <= maxPathLength, trimmed.allSatisfy({ pathCharacters.contains($0) })
        else { return nil }

        return IconArtwork(minX: minX, minY: minY, width: width, height: height, path: trimmed)
    }

    /// A dashed square drawn as filled bars, because artwork is filled and never
    /// stroked. Not a question mark: that is the `default` icon, an icon the
    /// author has yet to choose, and a mistyped name must not read as that.
    public static let missing = IconArtwork(
        width: 24,
        height: 24,
        path:
            "M2 2h7v2h-7z M15 2h7v2h-7z M2 20h7v2h-7z M15 20h7v2h-7z "
            + "M2 2h2v7h-2z M2 15h2v7h-2z M20 2h2v7h-2z M20 15h2v7h-2z"
    )
}
