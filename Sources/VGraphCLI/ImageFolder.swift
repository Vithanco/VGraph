import App
import Foundation
import VGraph

/// The images of a document, which lie beside it or with it in an archive.
public struct ImageFolder: ForReadImages {
    private enum Place {
        case folder(URL)
        case archive(DiagramArchive)
    }

    private let place: Place
    private let logger: PrintLogger
    /// A report draws the same image in several pictures.
    private let read = Read()

    private final class Read {
        var images: [ImageAddress: ImageFile?] = [:]
    }

    /// The current folder for a document that is read from standard input.
    public init(of document: String?, logger: PrintLogger = PrintLogger()) {
        self.place = .folder(
            document.map { URL(fileURLWithPath: $0).deletingLastPathComponent() }
                ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true))
        self.logger = logger
    }

    public init(in archive: DiagramArchive, logger: PrintLogger = PrintLogger()) {
        self.place = .archive(archive)
        self.logger = logger
    }

    public func image(at address: ImageAddress) -> ImageFile? {
        if let known = read.images[address] { return known }
        let image: ImageFile?
        switch place {
        case .folder(let folder): image = load(address, in: folder)
        case .archive(let archive):
            image = archive.image(at: address)
            if image == nil { logger.warn("\(address.written) is not in the archive, or is no image VGraph can show") }
        }
        read.images[address] = .some(image)
        return image
    }

    private func load(_ address: ImageAddress, in folder: URL) -> ImageFile? {
        let root = folder.resolvingSymlinksInPath().standardizedFileURL.path
        let path = address.pathBesideDocument
        let file = folder.appendingPathComponent(path).resolvingSymlinksInPath().standardizedFileURL
        // Before the comparison: a symlink is only resolved in a path that exists.
        guard FileManager.default.fileExists(atPath: file.path) else {
            if case .web = address {
                logger.warn("\(address.written) is not loaded: only the editor loads images from the web")
            } else {
                logger.warn("\(path) was not found in \(root)")
            }
            return nil
        }
        guard file.path.hasPrefix(root == "/" ? root : root + "/") else {
            logger.warn("\(path) leads out of the document's folder")
            return nil
        }
        guard let image = (try? Data(contentsOf: file)).flatMap({ ImageFile([UInt8]($0)) }) else {
            logger.warn("\(path) \(ImageFile.refusal)")
            return nil
        }
        return image
    }
}
