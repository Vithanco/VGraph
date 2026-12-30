import App
import Foundation
import VGraph

public struct ImageFolder: ForReadImages {
    private let folder: URL
    private let logger: PrintLogger
    /// A report draws the same image in several pictures.
    private let read = Read()

    private final class Read {
        var images: [ImageAddress: ImageFile?] = [:]
    }

    /// The current folder for a document that is read from standard input.
    public init(of document: String?, logger: PrintLogger = PrintLogger()) {
        self.folder =
            document.map { URL(fileURLWithPath: $0).deletingLastPathComponent() }
            ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
        self.logger = logger
    }

    public func image(at address: ImageAddress) -> ImageFile? {
        if let known = read.images[address] { return known }
        let image = load(address)
        read.images[address] = .some(image)
        return image
    }

    private func load(_ address: ImageAddress) -> ImageFile? {
        guard case .file(let path) = address else {
            logger.warn("\(address.written) is not loaded: only the editor loads images from the web")
            return nil
        }
        let root = folder.resolvingSymlinksInPath().standardizedFileURL.path
        // Compendium on Windows writes them with backslashes.
        let file = folder.appendingPathComponent(path.replacingOccurrences(of: "\\", with: "/")).resolvingSymlinksInPath().standardizedFileURL
        // Before the comparison: a symlink is only resolved in a path that exists.
        guard FileManager.default.fileExists(atPath: file.path) else {
            logger.warn("\(path) was not found in \(root)")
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
