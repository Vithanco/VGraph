/// A VGL and the images it names in one zip, so that unpacking it gives the folder it
/// stands for: ADR-0051.
public struct DiagramArchive: Sendable {
    public static let fileExtension = "vglz"

    public enum Refusal: Error, Equatable, Sendable {
        case damaged
        case noDiagram
        case severalDiagrams
        case tooLarge

        /// Follows the name of the file.
        public var reason: String {
            switch self {
            case .damaged: return "is damaged"
            case .noDiagram: return "holds no .vgl file"
            case .severalDiagrams: return "holds more than one .vgl file, so it does not say which one to open"
            case .tooLarge: return "holds more than 250 MB"
            }
        }
    }

    private static let largest = 250_000_000

    public let vgl: String
    private let folder: String
    private let zip: ZipFile

    public static func isArchive(_ bytes: [UInt8]) -> Bool {
        // The second is an empty one.
        bytes.starts(with: [0x50, 0x4B, 3, 4]) || bytes.starts(with: [0x50, 0x4B, 5, 6])
    }

    public init(_ bytes: [UInt8]) throws(VError) {
        guard let zip = ZipFile(bytes) else { throw .archiveRefused(.damaged) }
        guard zip.size <= Self.largest else { throw .archiveRefused(.tooLarge) }
        // macOS keeps a file of its own beside each one, under the same name.
        let diagrams = zip.paths.filter { $0.lowercased().hasSuffix(".vgl") && !$0.hasPrefix("__MACOSX/") }
        func depth(_ path: String) -> Int { path.utf8.reduce(0) { $1 == UInt8(ascii: "/") ? $0 + 1 : $0 } }
        guard let outermost = diagrams.map({ depth($0) }).min() else { throw .archiveRefused(.noDiagram) }
        let candidates = diagrams.filter { depth($0) == outermost }
        guard candidates.count == 1, let path = candidates.first else { throw .archiveRefused(.severalDiagrams) }
        guard let text = zip.contents(of: path) else { throw .archiveRefused(.damaged) }
        self.zip = zip
        self.vgl = String(decoding: text, as: UTF8.self)
        self.folder = path.lastIndex(of: "/").map { String(path[...$0]) } ?? ""
    }

    public func image(at address: ImageAddress) -> ImageFile? {
        zip.contents(of: folder + address.pathBesideDocument).flatMap { ImageFile($0) }
    }

    public static func bytes(vgl: String, named name: String, images: [ImageAddress: ImageFile]) -> [UInt8] {
        // Two spellings of one path are one file.
        let files = [String: ImageFile](images.map { ($0.key.pathBesideDocument, $0.value) }, uniquingKeysWith: { first, _ in first })
        let document = String(name.map { $0 == "/" ? "-" : $0 }) + ".vgl"
        return ZipFile.bytes(
            [(document, Array(vgl.utf8))] + files.keys.sorted().compactMap { path in files[path].map { (path, $0.bytes) } })
    }
}

extension ImageAddress {
    /// Where the image lies in the folder of the document. An image from the web has a
    /// place there too, for the copy an archive keeps of it.
    public var pathBesideDocument: String {
        switch self {
        case .file(let path):
            return path.split { $0 == "/" || $0 == "\\" }.filter { $0 != "." }.joined(separator: "/")
        case .web(let url):
            // Many images on the web are called `image.jpg`, hence the number.
            let name = self.name.map { character in
                switch character {
                case "a"..."z", "A"..."Z", "0"..."9", ".": return character
                default: return "-"
                }
            }
            return "web/" + String(checksum(Array(url.utf8)), radix: 16) + "-" + String(name.suffix(60))
        }
    }
}
