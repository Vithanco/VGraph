/// An image every browser shows: ADR-0051 says why these five and no others.
public struct ImageFile: Sendable, Equatable {
    /// Said of a file that is none.
    public static let refusal = "is not a JPEG, PNG, GIF, WebP or SVG image: save it as one of these"

    /// As in a data address: `image/png`.
    public let type: String
    /// In pixels, as it is seen; an SVG may not say.
    public let size: VSize?
    public let dataAddress: String

    /// Read from the bytes: the name of a file, or what a website says of it, may be wrong.
    public init?(_ bytes: [UInt8]) {
        guard let (type, size) = Self.recognize(bytes) else { return nil }
        self.type = type
        self.size = size
        self.dataAddress = "data:\(type);base64," + Self.base64(bytes)
    }

    /// Checked like any other bytes: a saved drawing can come from anyone.
    public init?(dataAddress: String) {
        guard dataAddress.hasPrefix("data:"), let comma = dataAddress.utf8.firstIndex(of: UInt8(ascii: ",")),
            dataAddress[..<comma].hasSuffix(";base64"),
            let bytes = Self.bytes(base64: dataAddress[dataAddress.utf8.index(after: comma)...].utf8)
        else { return nil }
        self.init(bytes)
    }

    public var bytes: [UInt8] {
        dataAddress.utf8.firstIndex(of: UInt8(ascii: ",")).flatMap { Self.bytes(base64: dataAddress[dataAddress.utf8.index(after: $0)...].utf8) }
            ?? []
    }

    private static func recognize(_ bytes: [UInt8]) -> (String, VSize?)? {
        let reader = ByteReader(bytes)
        if reader.has([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A], at: 0) {
            return size(reader.number(at: 16, count: 4), reader.number(at: 20, count: 4)).map { ("image/png", $0) }
        }
        if reader.has("GIF8", at: 0) {
            return size(reader.number(at: 6, count: 2, littleEndian: true), reader.number(at: 8, count: 2, littleEndian: true)).map {
                ("image/gif", $0)
            }
        }
        if reader.has([0xFF, 0xD8], at: 0) { return jpegSize(reader).map { ("image/jpeg", $0) } }
        if reader.has("RIFF", at: 0), reader.has("WEBP", at: 8) { return webpSize(reader).map { ("image/webp", $0) } }
        return drawingTag(bytes).map { ("image/svg+xml", drawingSize($0)) }
    }

    private static func size(_ width: Int?, _ height: Int?) -> VSize? {
        guard let width, let height, width > 0, height > 0 else { return nil }
        return VSize(width: Double(width), height: Double(height))
    }

    // MARK: - JPEG

    private static func jpegSize(_ reader: ByteReader) -> VSize? {
        var at = 2
        var onItsSide = false
        while let marker = reader.number(at: at, count: 2), marker > 0xFF00 {
            // Any number of these may stand before a marker.
            guard marker != 0xFFFF else {
                at += 1
                continue
            }
            guard let length = reader.number(at: at + 2, count: 2), length >= 2 else { return nil }
            switch marker {
            case 0xFFE1:
                onItsSide = onItsSide || (exifOrientation(reader, at: at + 4).map { (5...8).contains($0) } ?? false)
            case 0xFFC4, 0xFFC8, 0xFFCC:
                break
            case 0xFFC0...0xFFCF:
                let height = reader.number(at: at + 5, count: 2)
                let width = reader.number(at: at + 7, count: 2)
                return onItsSide ? size(height, width) : size(width, height)
            default:
                break
            }
            at += 2 + length
        }
        return nil
    }

    /// 5 to 8 stand for a photo stored on its side, which a browser turns upright.
    private static func exifOrientation(_ reader: ByteReader, at start: Int) -> Int? {
        guard reader.has("Exif", at: start) else { return nil }
        let tiff = start + 6
        let little = reader.has("II", at: tiff)
        func number(_ at: Int, _ count: Int) -> Int? {
            reader.number(at: at, count: count, littleEndian: little)
        }
        guard let directory = number(tiff + 4, 4), reader.contains(directory), let entries = number(tiff + directory, 2) else { return nil }
        return (0..<entries).lazy.map { tiff + directory + 2 + $0 * 12 }
            .first { number($0, 2) == 0x0112 }
            .flatMap { number($0 + 8, 2) }
    }

    // MARK: - WebP

    private static func webpSize(_ reader: ByteReader) -> VSize? {
        if reader.has("VP8X", at: 12) {
            return size(
                reader.number(at: 24, count: 3, littleEndian: true).map { $0 + 1 }, reader.number(at: 27, count: 3, littleEndian: true).map { $0 + 1 }
            )
        }
        if reader.has("VP8L", at: 12), let bits = reader.number(at: 21, count: 4, littleEndian: true) {
            return size((bits & 0x3FFF) + 1, ((bits >> 14) & 0x3FFF) + 1)
        }
        if reader.has("VP8 ", at: 12) {
            return size(
                reader.number(at: 26, count: 2, littleEndian: true).map { $0 & 0x3FFF },
                reader.number(at: 28, count: 2, littleEndian: true).map { $0 & 0x3FFF })
        }
        return nil
    }

    // MARK: - SVG

    /// The attributes of the outermost tag, when that is `<svg>`: a page that contains a drawing is not one.
    private static func drawingTag(_ bytes: [UInt8]) -> [Substring: Substring]? {
        let text = String(decoding: bytes.prefix(64_000), as: UTF8.self)
        var rest = text[...]
        if rest.unicodeScalars.first == "\u{FEFF}" { rest = Substring(rest.unicodeScalars.dropFirst()) }
        while true {
            rest = rest.drop { $0.isWhitespace }
            if rest.hasPrefix("<svg") { return attributes(rest.dropFirst(4)) }
            guard rest.hasPrefix("<?") || rest.hasPrefix("<!"),
                let end = text.range(of: rest.hasPrefix("<!--") ? "-->" : ">", from: rest.startIndex)
            else { return nil }
            rest = text[end.upperBound...]
        }
    }

    private static func attributes(_ tag: Substring) -> [Substring: Substring] {
        var result: [Substring: Substring] = [:]
        var rest = tag.drop { $0.isWhitespace }
        while let first = rest.first, first != ">", first != "/" {
            let name = rest.prefix { $0 != "=" && $0 != ">" && !$0.isWhitespace }
            rest = rest.dropFirst(name.count).drop { $0.isWhitespace }
            guard rest.first == "=" else { break }
            rest = rest.dropFirst().drop { $0.isWhitespace }
            guard let quote = rest.first, quote == "\"" || quote == "'" else { break }
            let value = rest.dropFirst().prefix { $0 != quote }
            result[name] = value
            rest = rest.dropFirst(value.count + 2).drop { $0.isWhitespace }
        }
        return result
    }

    private static func drawingSize(_ attributes: [Substring: Substring]) -> VSize? {
        func pixels(_ text: Substring?) -> Double? {
            text.flatMap { Double(String($0.hasSuffix("px") ? $0.dropLast(2) : $0)) }
        }
        if let width = pixels(attributes["width"]), let height = pixels(attributes["height"]) {
            return usable(width, height)
        }
        let box = (attributes["viewBox"] ?? "").split { $0 == "," || $0.isWhitespace }.compactMap { Double(String($0)) }
        return box.count == 4 ? usable(box[2], box[3]) : nil
    }

    private static func usable(_ width: Double, _ height: Double) -> VSize? {
        width.isFinite && height.isFinite && width > 0 && height > 0 ? VSize(width: width, height: height) : nil
    }

    // MARK: - Base64

    /// Foundation, which has this, is unavailable under Embedded Swift.
    private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/".utf8)
    private static let padding = UInt8(ascii: "=")

    private static func base64(_ bytes: [UInt8]) -> String {
        var text: [UInt8] = []
        text.reserveCapacity((bytes.count + 2) / 3 * 4)
        for start in stride(from: 0, to: bytes.count, by: 3) {
            let left = bytes.count - start
            let group = Int(bytes[start]) << 16 | (left > 1 ? Int(bytes[start + 1]) << 8 : 0) | (left > 2 ? Int(bytes[start + 2]) : 0)
            text.append(alphabet[group >> 18])
            text.append(alphabet[group >> 12 & 63])
            text.append(left > 1 ? alphabet[group >> 6 & 63] : padding)
            text.append(left > 2 ? alphabet[group & 63] : padding)
        }
        return String(decoding: text, as: UTF8.self)
    }

    private static func bytes(base64 text: Substring.UTF8View) -> [UInt8]? {
        let digits = text.prefix { $0 != padding }
        guard text.dropFirst(digits.count).allSatisfy({ $0 == padding }) else { return nil }
        var values = [Int](repeating: -1, count: 256)
        for (value, digit) in alphabet.enumerated() { values[Int(digit)] = value }
        var bytes: [UInt8] = []
        bytes.reserveCapacity(digits.count / 4 * 3 + 2)
        var group = 0
        var bits = 0
        for digit in digits {
            let value = values[Int(digit)]
            guard value >= 0 else { return nil }
            group = (group << 6 | value) & 0xFFFF
            bits += 6
            if bits >= 8 {
                bits -= 8
                bytes.append(UInt8(truncatingIfNeeded: group >> bits))
            }
        }
        return bytes
    }
}

/// Answers `nil` past the end, so a file cut short is no image rather than a crash.
private struct ByteReader {
    private let bytes: [UInt8]

    init(_ bytes: [UInt8]) { self.bytes = bytes }

    func has(_ expected: [UInt8], at start: Int) -> Bool {
        guard start >= 0, start <= bytes.count - expected.count else { return false }
        return expected.indices.allSatisfy { bytes[start + $0] == expected[$0] }
    }

    func has(_ expected: String, at start: Int) -> Bool { has(Array(expected.utf8), at: start) }

    /// Before calculating with a position a file gives: `Int` has 32 bits in a browser.
    func contains(_ position: Int) -> Bool { bytes.indices.contains(position) }

    func number(at start: Int, count: Int, littleEndian: Bool = false) -> Int? {
        guard start >= 0, start <= bytes.count - count else { return nil }
        let digits = bytes[start..<(start + count)]
        return (littleEndian ? digits.reversed() : Array(digits)).reduce(0) { $0 << 8 | Int($1) }
    }
}
