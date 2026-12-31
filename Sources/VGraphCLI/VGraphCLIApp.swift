import App
import Foundation
import VGraph

public struct PrintLogger: ForLogMessages {
    public let level: LogLevel
    private let sink: LogSink

    public init(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        sink: @escaping LogSink = { FileHandle.standardError.write(Data("\($0)\n".utf8)) }
    ) {
        self.level = LogLevel(environment: environment)
        self.sink = sink
    }

    public func log(_ message: String) { emit(.info, message) }
    public func warn(_ message: String) { emit(.warn, "WARN: " + message) }
    public func debug(_ message: String) { emit(.debug, "DEBUG: " + message) }
    public func error(_ message: String) { emit(.error, "ERROR: " + message) }

    private func emit(_ messageLevel: LogLevel, _ line: String) {
        guard messageLevel >= level else { return }
        sink(line)
    }
}

/// The CLI's fully-configured application. Only the logger and where images come from are
/// CLI-specific; the wiring is `NativePorts`, shared with MCP, the WASM editor and the tests.
public typealias VGraphCLIApp = VGraphApplication<NativePorts<PrintLogger, ImageFolder>>

extension VGraphCLIApp {
    public init(images: ImageFolder = ImageFolder(of: nil)) {
        self.init(ports: NativePorts(logger: PrintLogger(), images: images))
    }
}

/// A `.vgl`, or a `.vglz` whatever it is called.
struct ReadDocument {
    let vgl: String
    let images: ImageFolder
    let app: VGraphCLIApp

    init(_ path: String?) throws {
        let data = try path.map { try Data(contentsOf: URL(fileURLWithPath: $0)) } ?? FileHandle.standardInput.readToEnd() ?? Data()
        let bytes = [UInt8](data)
        if DiagramArchive.isArchive(bytes) {
            let archive = try DiagramArchive(bytes)
            vgl = archive.vgl
            images = ImageFolder(in: archive)
        } else {
            guard let text = String(validating: bytes, as: UTF8.self) else { throw CocoaError(.fileReadInapplicableStringEncoding) }
            vgl = text
            images = ImageFolder(of: path)
        }
        app = VGraphCLIApp(images: images)
    }
}

/// An image that is not found is left out, which `ImageFolder` warns about.
func archive(_ document: ReadDocument, named name: String) throws -> Data {
    let graph = try document.app.parseGraph(document.vgl)
    let images = graph.imageAddresses.compactMap { address in document.images.image(at: address).map { (address, $0) } }
    return Data(
        DiagramArchive.bytes(
            vgl: try document.app.exportDocument(graph: graph), named: name, images: Dictionary(images, uniquingKeysWith: { first, _ in first })))
}
