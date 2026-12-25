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
        subcommands: [Dot.self, Svg.self, Vgl.self, Debug.self, Describe.self, Review.self]
    )
}

// MARK: - Shared Options

struct IOOptions: ParsableArguments {
    @Option(name: .long, help: "VGL model file to read (default: stdin)")
    var input: String?

    @Option(name: .long, help: "Output file to write (default: stdout)")
    var output: String?

    func readInput() throws -> String {
        if let path = input {
            return try String(contentsOfFile: path, encoding: .utf8)
        }
        var lines: [String] = []
        while let line = readLine(strippingNewline: false) {
            lines.append(line)
        }
        return lines.joined()
    }

    func writeOutput(_ content: String) throws {
        if let path = output {
            try content.write(toFile: path, atomically: true, encoding: .utf8)
        } else {
            print(content)
        }
    }
}

// MARK: - Subcommands

struct Dot: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Convert a VGL model to Graphviz DOT format"
    )

    @OptionGroup var io: IOOptions

    func run() throws {
        let graph = try io.readInput()
        let app = VGraphCLIApp()
        do {
            let result = try app.vithancoGraphToDot(graph)
            try io.writeOutput(result)
        } catch {
            FileHandle.standardError.write(Data("Error: \(error)\n".utf8))
            throw ExitCode.failure
        }
    }
}

struct Svg: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Render a VGL model to SVG with full layout and styles"
    )

    @OptionGroup var io: IOOptions

    @Option(name: .long, help: "Name of the view to render (default: the model)")
    var view: String?

    func run() throws {
        let graph = try io.readInput()
        let app = VGraphCLIApp()
        do {
            let result = try app.renderGraph(graph, view: view)
            try io.writeOutput(result.rendered)

            // Write quality report to stderr (secondary output)
            if let qualityText = result.qualityReport.formatted() {
                FileHandle.standardError.write(Data("\(qualityText)\n".utf8))
            }
        } catch {
            FileHandle.standardError.write(Data("Error: \(error)\n".utf8))
            throw ExitCode.failure
        }
    }
}

struct Vgl: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Parse and re-export a VGL model to canonical VGL format"
    )

    @OptionGroup var io: IOOptions

    func run() throws {
        let graph = try io.readInput()
        let app = VGraphCLIApp()
        do {
            let result = try app.exportToVGL(graph)
            try io.writeOutput(result)
        } catch {
            FileHandle.standardError.write(Data("Error: \(error)\n".utf8))
            throw ExitCode.failure
        }
    }
}

struct Debug: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Print debug info about a parsed VGL model"
    )

    @OptionGroup var io: IOOptions

    func run() throws {
        let graph = try io.readInput()
        let app = VGraphCLIApp()
        do {
            let parsedGraph = try app.parseGraph(graph)
            let typedGraph = parsedGraph.typedGraph

            var output = parsedGraph.debugDescription
            output += "\n\nTypedGraph stats:"
            output += "\n  Nodes: \(typedGraph.nodes.count)"
            output += "\n  Edges: \(typedGraph.edges.count)"
            output += "\n  Node types: \(typedGraph.nodeTypes.count)"
            output += "\n  Edge types: \(typedGraph.edgeTypes.count)"

            try io.writeOutput(output)
        } catch {
            FileHandle.standardError.write(Data("Error: \(error)\n".utf8))
            throw ExitCode.failure
        }
    }
}

struct Describe: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Print the self-describing Markdown document for a notation",
        discussion: "Example: vgraph describe --notation IBIS, vgraph describe --file mine.vgl, or vgraph describe --common"
    )

    @Option(name: .long, help: "Notation name (e.g. IBIS, Timeline, CLD, ConceptMap, …)")
    var notation: String?

    @Option(name: .long, help: "A VGL document: describe the notation it is written in, its vnotation included")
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
        let described: String?
        do {
            switch (format, file) {
            case (.markdown, let file?):
                described = try app.describeNotation(in: String(contentsOfFile: file, encoding: .utf8), title: title)
            case (.markdown, nil):
                described = common ? app.describeCommonChecks() : notation.flatMap { app.describeNotation($0, title: title) }
            case (.json, let file?):
                described = try Self.json(of: app.describeRules(in: String(contentsOfFile: file, encoding: .utf8)))
            case (.json, nil):
                described = try (common ? app.describeCommonRules() : notation.flatMap { app.describeRules($0) })
                    .map(Self.json)
            }
        } catch {
            FileHandle.standardError.write(Data("Error: \(error)\n".utf8))
            throw ExitCode.failure
        }
        guard let markdown = described else {
            FileHandle.standardError.write(
                Data(
                    "Error: no built-in notation '\(notation ?? "")' (describe a vnotation with --file)\n".utf8
                ))
            throw ExitCode.failure
        }
        do {
            if let path = output {
                try markdown.write(toFile: path, atomically: true, encoding: .utf8)
            } else {
                print(markdown)
            }
        } catch {
            FileHandle.standardError.write(Data("Error: \(error)\n".utf8))
            throw ExitCode.failure
        }
    }
}

struct Review: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Print the review report of a CRT, FRT or TRT as Markdown: its reservations and what still needs a look"
    )

    @OptionGroup var io: IOOptions

    func run() throws {
        let graph = try io.readInput()
        do {
            guard let report = try VGraphCLIApp().reviewReport(graph) else {
                FileHandle.standardError.write(Data("Error: only a CRT, FRT or TRT can be reviewed so far\n".utf8))
                throw ExitCode.failure
            }
            try io.writeOutput(report)
        } catch let error as VError {
            FileHandle.standardError.write(Data("Error: \(error)\n".utf8))
            throw ExitCode.failure
        }
    }
}

// MARK: - Entry Point

VGraphCLI.main()
