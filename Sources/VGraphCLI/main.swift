// Native CLI for VGraph — converts Vithanco graph notation to DOT, SVG, or VGL.

import App
import ArgumentParser
import Foundation
import VGraph

struct VGraphCLI: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "vgraph",
        abstract: "Convert a VGL model to DOT, SVG, or VGL.",
        discussion: "Reads a VGL model from --input <file> or stdin. Writes result to --output <file> or stdout.",
        version: EngineVersion.current,
        subcommands: [Dot.self, Svg.self, Vgl.self, Debug.self, Describe.self, WriteReport.self]
    )
}

// MARK: - Shared Options

struct IOOptions: ParsableArguments {
    @Option(name: .long, help: "VGL model to read, or a .vglz that holds one with its images (default: stdin)")
    var input: String?

    @Option(name: .long, help: "Output file to write (default: stdout)")
    var output: String?

    func read() throws -> ReadDocument { try ReadDocument(input) }

    func writeOutput(_ content: String) throws { try write(content, to: output) }
}

private func write(_ content: String, to path: String?) throws {
    if let path {
        try content.write(toFile: path, atomically: true, encoding: .utf8)
    } else {
        print(content)
    }
}

private func reportingErrors<Result>(_ body: () throws -> Result) throws -> Result {
    do {
        return try body()
    } catch {
        FileHandle.standardError.write(Data("Error: \(error)\n".utf8))
        throw ExitCode.failure
    }
}

// MARK: - Subcommands

struct Dot: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Convert a VGL model to Graphviz DOT format"
    )

    @OptionGroup var io: IOOptions

    func run() throws {
        let document = try io.read()
        try reportingErrors { try io.writeOutput(document.app.vithancoGraphToDot(document.vgl)) }
    }
}

struct Svg: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Render a VGL model to SVG with full layout and styles"
    )

    @OptionGroup var io: IOOptions

    @Option(name: .long, help: "Name of the view to render (default: the diagram's defaultView, or the full model)")
    var view: String?

    func run() throws {
        let document = try io.read()
        try reportingErrors {
            let result = try document.app.renderAsOpened(document.vgl, view: view)
            try io.writeOutput(result.rendered)

            // Write quality report to stderr (secondary output)
            if let qualityText = result.qualityReport.formatted() {
                FileHandle.standardError.write(Data("\(qualityText)\n".utf8))
            }
        }
    }
}

struct Vgl: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Parse and re-export a VGL model to canonical VGL format",
        discussion: "With --output diagram.vglz, the diagram and its images are packed into that one file."
    )

    @OptionGroup var io: IOOptions

    func run() throws {
        let document = try io.read()
        try reportingErrors {
            if let output = io.output.map({ URL(fileURLWithPath: $0) }), output.pathExtension.lowercased() == DiagramArchive.fileExtension {
                try archive(document, named: output.deletingPathExtension().lastPathComponent).write(to: output, options: .atomic)
            } else {
                try io.writeOutput(document.app.exportToVGL(document.vgl))
            }
        }
    }
}

struct Debug: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Print debug info about a parsed VGL model"
    )

    @OptionGroup var io: IOOptions

    func run() throws {
        let document = try io.read()
        try reportingErrors { try io.writeOutput(document.app.debugReport(document.vgl)) }
    }
}

struct Describe: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Print the self-describing Markdown document for a notation",
        discussion: "Example: vgraph describe --notation IBIS, vgraph describe --file mine.vgl, or vgraph describe --common"
    )

    @Option(name: .long, help: "Notation name (e.g. IBIS, Timeline, CLD, ConceptMap, …)")
    var notation: String?

    @Option(name: .long, help: "A .vgl or .vglz: describe the notation it is written in, its vnotation included")
    var file: String?

    @Flag(name: .long, help: "Describe the checks every notation runs instead of one notation")
    var common = false

    @Option(name: .long, help: "Optional custom title to use as the Markdown H1")
    var title: String?

    @Option(name: .long, help: "Output file to write (default: stdout)")
    var output: String?

    @Option(name: .long, help: "markdown, or json: the rules alone, each with its counterexample")
    var format: Format = .markdown

    enum Format: String, ExpressibleByArgument {
        case markdown, json
    }

    /// For a page that builds its own list: `{"rules": [{"rule", "check", "counterexample"}]}`.
    static func json(of rules: [StatedRule]) throws -> String {
        let objects = rules.map { rule in
            ["rule": rule.rule, "check": rule.check, "counterexample": rule.counterexample].compactMapValues { $0 }
        }
        let data = try JSONSerialization.data(withJSONObject: ["rules": objects], options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return String(decoding: data, as: UTF8.self)
    }

    func validate() throws {
        guard [notation != nil, file != nil, common].filter({ $0 }).count == 1 else {
            throw ValidationError("Give one of --notation, --file or --common")
        }
    }

    func run() throws {
        let app = VGraphCLIApp()
        let described: String? = try reportingErrors {
            switch (format, file) {
            case (.markdown, let file?):
                return try app.describeNotation(in: ReadDocument(file).vgl, title: title)
            case (.markdown, nil):
                return common ? app.describeCommonChecks() : notation.flatMap { app.describeNotation($0, title: title) }
            case (.json, let file?):
                return try Self.json(of: app.describeRules(in: ReadDocument(file).vgl))
            case (.json, nil):
                return try (common ? app.describeCommonRules() : notation.flatMap { app.describeRules($0) })
                    .map(Self.json)
            }
        }
        guard let markdown = described else {
            FileHandle.standardError.write(
                Data(
                    "Error: no built-in notation '\(notation ?? "")' (describe a vnotation with --file)\n".utf8
                ))
            throw ExitCode.failure
        }
        try reportingErrors { try write(markdown, to: output) }
    }
}

extension Report.Kind {
    fileprivate var summary: String {
        switch self {
        case .standard:
            let usual = NotationRegistry.entries.filter { !$0.entry.reportedNodeTypes.isEmpty }
                .map { "\($0.id) (\($0.entry.reportedNodeTypes.map(\.id).joined(separator: ", ")))" }
            return "a picture of the whole diagram, a table of the nodes that matter most, then the details of each. "
                + "Some notations say which nodes those are: \(usual.joined(separator: ", ")). For others, use --type"
        case .review:
            return "the reservations of a \(NotationRegistry.reviewableNames), each with a picture of what is around it, "
                + "and what still needs a look"
        case .overview: return "a picture and a table of the nodes of some types, or of the whole diagram"
        case .details: return "for each node of some types, a picture and a table of what leads to it"
        case .findings: return "what the quality checks found, each problem with a picture of the nodes around it"
        }
    }
}

struct WriteReport: ParsableCommand {
    private static let names = Report.Kind.allCases.map(\.rawValue)
    private static let typed = Report.Kind.allCases.filter(\.takesNodeTypes).map(\.rawValue)

    static let configuration = CommandConfiguration(
        commandName: "report",
        abstract: "Write a report on a VGL model as Markdown",
        discussion: """
            \(Report.Kind.allCases.map { "\($0.rawValue): \($0.summary)." }.joined(separator: "\n"))

            With --output report.md, the pictures are saved beside it as report-1.svg, report-2.svg and so on. \
            Without it, only the text is printed.
            """
    )

    @Argument(help: "The report: \(names.joined(separator: " or "))")
    var name = Report.Kind.standard.rawValue

    @Option(name: .customLong("type"), help: "A node type to report on, for \(typed.joined(separator: ", ")); may be given several times")
    var types: [String] = []

    @Option(help: "How far a node's details go, as in a view: 'upstream all' (the default), 'downstream 2', '+1'")
    var reach: String?

    @OptionGroup var io: IOOptions

    func run() throws {
        let document = try io.read()
        try reportingErrors {
            guard let output = io.output else {
                return try io.writeOutput(document.app.report(name, of: document.vgl, nodeTypes: types, reach: reach).text)
            }
            let file = URL(fileURLWithPath: output)
            let stem = file.deletingPathExtension().lastPathComponent
            let written = try document.app.report(name, of: document.vgl, nodeTypes: types, reach: reach) { "\(stem)-\($0).svg" }
            for picture in written.pictures {
                try write(picture.rendered, to: file.deletingLastPathComponent().appendingPathComponent(picture.name).path)
            }
            try io.writeOutput(written.text)
        }
    }
}

// MARK: - Entry Point

VGraphCLI.main()
