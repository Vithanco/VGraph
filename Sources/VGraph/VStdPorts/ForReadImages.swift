/// Outbound port for the images a diagram names. `nil` for one that cannot be shown,
/// whatever the reason: the drawing marks its place and goes on.
///
/// An adapter never loads a web address on its own account, and never leaves the
/// diagram's folder: ADR-0051.
public protocol VForReadImages {
    func image(at address: ImageAddress) -> ImageFile?
}
