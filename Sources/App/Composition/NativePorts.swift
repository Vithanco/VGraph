import VGLanguage
import VGraph
import VGraphMarkdown
import VGraphSVG
import VGraphvizLib

/// Every port wired to its real adapter. Shared by the CLI, MCP, the WASM
/// editor and the tests — only the logger and where images come from differ, and one
/// shared wiring is what stops them drifting apart.
public struct NativePorts<Logger: ForLogMessages, Images: ForReadImages>: AppPorts {
    public let logger: Logger
    public let parser: VGraphParser<Logger>
    public let highlighter: VGraphParser<Logger>
    public let renderer: VSVGRenderer<Logger>
    public let layoutEngine: GraphvizLibLayoutEngine<Logger>
    public let documentExporter: VGLExporter
    public let fragments: VGLFragments<Logger>
    public let reportWriter = MarkdownReportWriter()
    public let images: Images

    public init(logger: Logger, images: Images) {
        // One instance for both ports: semantic highlighting reuses its parse.
        let parser = VGraphParser(logger: logger)
        self.logger = logger
        self.parser = parser
        self.highlighter = parser
        self.renderer = VSVGRenderer(logger: logger)
        self.layoutEngine = GraphvizLibLayoutEngine(logger: logger)
        self.documentExporter = VGLExporter()
        self.fragments = VGLFragments(logger: logger)
        self.images = images
    }
}

extension NativePorts where Images == NullImages {
    public init(logger: Logger) {
        self.init(logger: logger, images: NullImages())
    }
}

/// Parsing, export, history and quality analysis, with no rendering or layout —
/// for hosts that only handle documents as text.
public struct ParseOnlyPorts<Logger: ForLogMessages>: AppPorts {
    public let logger: Logger
    public let parser: VGraphParser<Logger>
    public let highlighter: VGraphParser<Logger>
    public let renderer = NullRenderer()
    public let layoutEngine = NullLayoutEngine()
    public let documentExporter = VGLExporter()
    public let fragments: VGLFragments<Logger>
    public let reportWriter = MarkdownReportWriter()
    public let images = NullImages()

    public init(logger: Logger) {
        let parser = VGraphParser(logger: logger)
        self.logger = logger
        self.parser = parser
        self.highlighter = parser
        self.fragments = VGLFragments(logger: logger)
    }
}
