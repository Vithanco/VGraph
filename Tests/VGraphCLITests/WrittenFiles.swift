import Foundation

@testable import vgraph_cli

/// The files `command` writes for `vgl`, by name: `output` and any beside it.
func filesWritten(by command: [String], for vgl: String, to output: String) throws -> [String: String] {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let input = folder.appendingPathComponent("in.vgl")
    try vgl.write(to: input, atomically: true, encoding: .utf8)
    var command = try VGraphCLI.parseAsRoot(
        command + ["--input", input.path, "--output", folder.appendingPathComponent(output).path])
    try command.run()
    let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0 != "in.vgl" }
    return try Dictionary(
        uniqueKeysWithValues: names.map { ($0, try String(contentsOf: folder.appendingPathComponent($0), encoding: .utf8)) })
}
