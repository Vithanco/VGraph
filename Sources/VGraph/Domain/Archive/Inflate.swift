/// Unpacks what a zip calls "deflated" (RFC 1951). `nil` for damaged data, or for data that
/// unpacks into more than `size`, which a small file can do to fill the memory.
func inflated(_ packed: ArraySlice<UInt8>, size: Int) -> [UInt8]? {
    var input = Bits(packed)
    var output: [UInt8] = []
    while true {
        guard let last = input.next(1), let kind = input.next(2) else { return nil }
        let isWhole: Bool
        switch kind {
        case 0: isWhole = copyStored(&input, to: &output, size: size)
        case 1: isWhole = unpack(&input, .fixed, to: &output, size: size)
        case 2: isWhole = BlockCodes(&input).map { unpack(&input, $0, to: &output, size: size) } ?? false
        default: isWhole = false
        }
        guard isWhole else { return nil }
        if last == 1 { return output }
    }
}

private struct Bits {
    private var rest: ArraySlice<UInt8>
    private var held = 0
    private var count = 0

    init(_ bytes: ArraySlice<UInt8>) { rest = bytes }

    /// At most 16, so that `held` fits 32 bits.
    mutating func next(_ wanted: Int) -> Int? {
        while count < wanted {
            guard let byte = rest.popFirst() else { return nil }
            held |= Int(byte) << count
            count += 8
        }
        defer {
            held >>= wanted
            count -= wanted
        }
        return held & ((1 << wanted) - 1)
    }

    mutating func wholeBytes(_ wanted: Int) -> ArraySlice<UInt8>? {
        held = 0
        count = 0
        guard rest.count >= wanted else { return nil }
        defer { rest = rest.dropFirst(wanted) }
        return rest.prefix(wanted)
    }
}

/// A code is told by its length alone: shorter ones come first, and equal ones in the order of what they stand for.
private struct Codes {
    private var counts = [Int](repeating: 0, count: 16)
    private var symbols: [Int] = []

    init(lengths: ArraySlice<Int>) {
        for length in 1...15 {
            for (symbol, _) in lengths.enumerated().filter({ $0.element == length }) {
                symbols.append(symbol)
                counts[length] += 1
            }
        }
    }

    func next(_ input: inout Bits) -> Int? {
        var code = 0
        var first = 0
        var before = 0
        for length in 1...15 {
            guard let bit = input.next(1) else { return nil }
            code = code << 1 | bit
            first <<= 1
            // Negative in a table that promises more codes than there can be.
            if code >= first, code - first < counts[length] { return symbols[before + code - first] }
            first += counts[length]
            before += counts[length]
        }
        return nil
    }
}

private struct BlockCodes {
    let literals: Codes
    let distances: Codes

    static let fixed = BlockCodes(
        literals: Codes(
            lengths: ([Int](repeating: 8, count: 144) + [Int](repeating: 9, count: 112) + [Int](repeating: 7, count: 24)
                + [Int](repeating: 8, count: 8))[...]),
        distances: Codes(lengths: [Int](repeating: 5, count: 30)[...]))

    private init(literals: Codes, distances: Codes) {
        self.literals = literals
        self.distances = distances
    }

    private static let lengthOrder = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]

    init?(_ input: inout Bits) {
        guard let literals = input.next(5), let distances = input.next(5), let given = input.next(4) else { return nil }
        var ofLengths = [Int](repeating: 0, count: 19)
        for symbol in Self.lengthOrder.prefix(given + 4) {
            guard let length = input.next(3) else { return nil }
            ofLengths[symbol] = length
        }
        let codes = Codes(lengths: ofLengths[...])
        let total = literals + 257 + distances + 1
        var lengths: [Int] = []
        while lengths.count < total {
            guard let symbol = codes.next(&input) else { return nil }
            switch symbol {
            case 16:
                guard let last = lengths.last, let more = input.next(2) else { return nil }
                lengths += [Int](repeating: last, count: 3 + more)
            case 17, 18:
                guard let more = input.next(symbol == 17 ? 3 : 7) else { return nil }
                lengths += [Int](repeating: 0, count: (symbol == 17 ? 3 : 11) + more)
            default:
                lengths.append(symbol)
            }
        }
        guard lengths.count == total else { return nil }
        self.init(literals: Codes(lengths: lengths[..<(literals + 257)]), distances: Codes(lengths: lengths[(literals + 257)...]))
    }
}

private func copyStored(_ input: inout Bits, to output: inout [UInt8], size: Int) -> Bool {
    guard let head = input.wholeBytes(4), let first = head.first, let second = head.dropFirst().first else { return false }
    let count = Int(first) | Int(second) << 8
    guard count <= size - output.count, let bytes = input.wholeBytes(count) else { return false }
    output += bytes
    return true
}

private let lengthBases = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
private let lengthBits = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
private let distanceBases = [
    1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577,
]

private func unpack(_ input: inout Bits, _ codes: BlockCodes, to output: inout [UInt8], size: Int) -> Bool {
    while let symbol = codes.literals.next(&input) {
        if symbol == 256 { return true }
        if symbol < 256 {
            guard output.count < size else { return false }
            output.append(UInt8(symbol))
            continue
        }
        guard symbol - 257 < lengthBases.count, let more = input.next(lengthBits[symbol - 257]),
            let distance = codes.distances.next(&input), distance < distanceBases.count, let further = input.next(max(0, distance / 2 - 1))
        else { return false }
        let count = lengthBases[symbol - 257] + more
        let back = distanceBases[distance] + further
        guard back <= output.count, count <= size - output.count else { return false }
        for _ in 0..<count { output.append(output[output.count - back]) }
    }
    return false
}
