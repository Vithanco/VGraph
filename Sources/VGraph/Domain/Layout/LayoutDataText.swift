/// The JSON-like text layout values are stored as. Hand-written because Embedded
/// Swift has no `JSONEncoder`; only what `EdgeLayoutData` and `Shape` write is read.
///
/// Read as bytes: a drawing reads every line several times, and going through
/// characters took more than half the time a map of 500 nodes needs.
enum LayoutDataText {
    typealias Text = ArraySlice<UInt8>

    static func text(_ string: String) -> Text { Array(string.utf8)[...] }

    static func point(_ point: VPoint) -> String {
        "{\"x\":\(point.x),\"y\":\(point.y)}"
    }

    /// The string value that follows `"key":`, or nil when there is none or it is empty.
    static func string(_ key: String, in text: Text) -> String? {
        guard let start = end(of: "\"\(key)\":\"", in: text) else { return nil }
        var value: [UInt8] = []
        var escaped = false
        for byte in text[start...] {
            if escaped {
                value.append(byte == UInt8(ascii: "n") ? UInt8(ascii: "\n") : byte)
                escaped = false
            } else if byte == UInt8(ascii: "\\") {
                escaped = true
            } else if byte == UInt8(ascii: "\"") {
                break
            } else {
                value.append(byte)
            }
        }
        return value.isEmpty ? nil : String(decoding: value, as: UTF8.self)
    }

    static func double(_ key: String, in text: Text) -> Double? {
        end(of: "\"\(key)\":", in: text).flatMap { number(at: $0, in: text)?.value }
    }

    /// Every `{"x":…,"y":…}` in `text`, in order.
    static func points(in text: Text) -> [VPoint] {
        var points: [VPoint] = []
        var rest = text
        while let start = end(of: "{\"x\":", in: rest) {
            rest = rest[start...]
            guard let x = number(at: start, in: rest), let next = end(of: ",\"y\":", in: rest[x.end...].prefix(5)),
                let y = number(at: next, in: rest)
            else { continue }
            points.append(VPoint(x: x.value, y: y.value))
            rest = rest[y.end...]
        }
        return points
    }

    /// The text between the braces of the object `"key":{…}`, braces inside
    /// strings not counting.
    static func object(_ key: String, in text: Text) -> Text? {
        objectRange(key, in: text).map { text[$0] }
    }

    static func objectRange(_ key: String, in text: Text) -> Range<Int>? {
        guard let start = end(of: "\"\(key)\":{", in: text) else { return nil }
        var depth = 1
        var inString = false
        var escaped = false
        for index in start..<text.endIndex {
            let byte = text[index]
            if escaped {
                escaped = false
            } else if byte == UInt8(ascii: "\\") {
                escaped = inString
            } else if byte == UInt8(ascii: "\"") {
                inString.toggle()
            } else if !inString && byte == UInt8(ascii: "{") {
                depth += 1
            } else if !inString && byte == UInt8(ascii: "}") {
                depth -= 1
                if depth == 0 { return start..<index }
            }
        }
        return nil
    }

    static func end(of pattern: String, in text: Text) -> Int? {
        let pattern = Array(pattern.utf8)
        guard text.count >= pattern.count else { return nil }
        return (text.startIndex...(text.endIndex - pattern.count)).first { start in
            pattern.indices.allSatisfy { text[start + $0] == pattern[$0] }
        }.map { $0 + pattern.count }
    }

    private static func number(at start: Int, in text: Text) -> (value: Double, end: Int)? {
        let digits = text[start...].prefix { byte in
            byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9") || byte == UInt8(ascii: ".") || byte == UInt8(ascii: "-")
                || byte == UInt8(ascii: "+") || byte == UInt8(ascii: "e") || byte == UInt8(ascii: "E")
        }
        return Double(String(decoding: digits, as: UTF8.self)).map { ($0, digits.endIndex) }
    }
}
