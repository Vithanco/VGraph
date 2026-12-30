// What a renderer makes of text handed back to it. Declared beside the ports
// that answer with it, as `RenderResult` is.

/// Whether text is a [[Diagram as document]], a picture in the renderer's
/// format carrying no VGL, or not the renderer's output at all.
public enum Recognition: Sendable, Equatable {
    /// `images` are those the drawing showed.
    case document(vgl: String, images: [ImageAddress: ImageFile] = [:])
    /// Whoever wrote it: only the format is the renderer's.
    case picture
    /// Plain text, which may be VGL.
    case notRendered

    public var vgl: String? {
        if case .document(let vgl, _) = self { return vgl }
        return nil
    }

    public var images: [ImageAddress: ImageFile] {
        if case .document(_, let images) = self { return images }
        return [:]
    }
}
