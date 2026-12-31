import VGraph

/// A document on its way into a `.vglz`, with the images the editor has. Those it lacks
/// do not hold up the save, but whoever sends the file on needs to know.
public struct SavedArchive {
    public let name: String
    public let bytes: [UInt8]
    public let status: String

    public init(vgl: String, named document: String, images addresses: Set<ImageAddress>, known: (ImageAddress) -> ImageFile?) {
        var images: [ImageAddress: ImageFile] = [:]
        for address in addresses { images[address] = known(address) }
        let missing = addresses.filter { images[$0] == nil }.map { $0.written }.sorted()
        name = document + "." + DiagramArchive.fileExtension
        bytes = DiagramArchive.bytes(vgl: vgl, named: document, images: images)
        status =
            missing.isEmpty
            ? "Saved \(name)"
            : "Saved \(name) without \(missing.joined(separator: ", ")): click the dashed box to add the image, then save again"
    }
}
