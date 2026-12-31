/// Foundation has no zip, and is unavailable under Embedded Swift.
struct ZipFile: Sendable {
    private struct Entry {
        let method: Int
        let packed: Int
        let size: Int
        let checksum: Int
        let start: Int
    }

    private let bytes: [UInt8]
    private let entries: [String: Entry]
    /// Of everything in it, once unpacked.
    let size: Int

    var paths: [String] { entries.keys.sorted() }

    init?(_ bytes: [UInt8]) {
        func number(_ start: Int, _ count: Int) -> Int? { littleEndian(bytes, at: start, count: count) }

        // A comment of up to 65535 bytes may follow the end of the directory.
        let ends = stride(from: bytes.count - 22, through: max(0, bytes.count - 22 - 0xFFFF), by: -1)
        guard let end = ends.first(where: { number($0, 4) == Signature.end }), let count = number(end + 10, 2), var at = number(end + 16, 4)
        else { return nil }
        var entries: [String: Entry] = [:]
        var total = 0
        for _ in 0..<count {
            guard number(at, 4) == Signature.entry, let method = number(at + 10, 2), let checksum = number(at + 16, 4),
                let packed = number(at + 20, 4), let size = number(at + 24, 4), let nameLength = number(at + 28, 2),
                let extra = number(at + 30, 2), let comment = number(at + 32, 2), let start = number(at + 42, 4),
                nameLength <= bytes.count - at - 46, packed >= 0, size >= 0
            else { return nil }
            let path = String(decoding: bytes[(at + 46)..<(at + 46 + nameLength)], as: UTF8.self)
            entries[path] = Entry(method: method, packed: packed, size: size, checksum: checksum, start: start)
            total = size > Int(Int32.max) - total ? Int(Int32.max) : total + size
            at += 46 + nameLength + extra + comment
        }
        self.bytes = bytes
        self.entries = entries
        self.size = total
    }

    func contents(of path: String) -> [UInt8]? {
        guard let entry = entries[path], littleEndian(bytes, at: entry.start, count: 4) == Signature.file,
            let name = littleEndian(bytes, at: entry.start + 26, count: 2), let extra = littleEndian(bytes, at: entry.start + 28, count: 2),
            entry.packed <= bytes.count - (entry.start + 30 + name + extra)
        else { return nil }
        let start = entry.start + 30 + name + extra
        let packed = bytes[start..<(start + entry.packed)]
        let contents: [UInt8]?
        switch entry.method {
        case 0: contents = Array(packed)
        case 8: contents = inflated(packed, size: entry.size)
        default: contents = nil
        }
        guard let contents, contents.count == entry.size, Int(truncatingIfNeeded: checksum(contents)) == entry.checksum else { return nil }
        return contents
    }

    /// Nothing is compressed: images hardly get smaller, and a VGL is small as it is.
    static func bytes(_ files: [(path: String, contents: [UInt8])]) -> [UInt8] {
        var written: [UInt8] = []
        var directory: [UInt8] = []
        for (path, contents) in files {
            let name = Array(path.utf8)
            let start = written.count
            // Version 2.0, a UTF-8 name, stored, 1 January 1980: the format has no "unknown" for a date.
            let common =
                littleEndian(20, 2) + littleEndian(0x0800, 2) + littleEndian(0, 4) + littleEndian(0x21, 2)
                + littleEndian(Int(truncatingIfNeeded: checksum(contents)), 4) + littleEndian(contents.count, 4)
                + littleEndian(contents.count, 4) + littleEndian(name.count, 2) + littleEndian(0, 2)
            written += littleEndian(Signature.file, 4) + common + name + contents
            directory += littleEndian(Signature.entry, 4) + littleEndian(20, 2) + common + littleEndian(0, 10) + littleEndian(start, 4) + name
        }
        let end =
            littleEndian(Signature.end, 4) + littleEndian(0, 4) + littleEndian(files.count, 2) + littleEndian(files.count, 2)
            + littleEndian(directory.count, 4) + littleEndian(written.count, 4) + littleEndian(0, 2)
        return written + directory + end
    }
}

private enum Signature {
    static let file = 0x0403_4B50
    static let entry = 0x0201_4B50
    static let end = 0x0605_4B50
}

/// `nil` past the end. Four bytes may give a negative number where `Int` has 32 bits, as in a browser.
private func littleEndian(_ bytes: [UInt8], at start: Int, count: Int) -> Int? {
    guard start >= 0, start <= bytes.count - count else { return nil }
    return (0..<count).reduce(0) { $0 | Int(bytes[start + $1]) << (8 * $1) }
}

private func littleEndian(_ number: Int, _ count: Int) -> [UInt8] {
    (0..<count).map { $0 < 4 ? UInt8(truncatingIfNeeded: number >> (8 * $0)) : 0 }
}

private let checksumTable: [UInt32] = (0..<256).map { byte in
    (0..<8).reduce(UInt32(byte)) { value, _ in value & 1 == 1 ? 0xEDB8_8320 ^ (value >> 1) : value >> 1 }
}

/// CRC-32, as every zip has it.
func checksum(_ bytes: [UInt8]) -> UInt32 {
    var value = ~UInt32(0)
    for byte in bytes { value = checksumTable[Int((value ^ UInt32(byte)) & 0xFF)] ^ (value >> 8) }
    return ~value
}
