/// In thousandths of an em, for characters the label's font lacks. The viewer picks
/// the font they are drawn in, so these are the widest seen in browsers.
enum FallbackWidths {

    static let emoji = 1300

    static func width(of scalar: Unicode.Scalar) -> Int? {
        if isDrawnAsEmoji(scalar) { return emoji }
        switch scalar.value {
        case 0x2190...0x21FF: return 1000  // arrows
        case 0x2300...0x2BFF: return 1000  // symbols, circled numbers, shapes, dingbats
        case 0x2E80...: return 1000  // CJK
        default: return nil
        }
    }

    /// The emoji variation selector and the enclosing keycap.
    static func makesEmoji(_ follower: Unicode.Scalar) -> Bool {
        follower.value == 0xFE0F || follower.value == 0x20E3
    }

    /// Unicode's `Emoji_Presentation`, rounded up to whole blocks above U+1F000.
    private static func isDrawnAsEmoji(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x231A...0x231B, 0x23E9...0x23EC, 0x23F0, 0x23F3, 0x25FD...0x25FE, 0x2614...0x2615, 0x2648...0x2653,
            0x267F, 0x2693, 0x26A1, 0x26AA...0x26AB, 0x26BD...0x26BE, 0x26C4...0x26C5, 0x26CE, 0x26D4, 0x26EA,
            0x26F2...0x26F3, 0x26F5, 0x26FA, 0x26FD, 0x2705, 0x270A...0x270B, 0x2728, 0x274C, 0x274E,
            0x2753...0x2755, 0x2757, 0x2795...0x2797, 0x27B0, 0x27BF, 0x2B1B...0x2B1C, 0x2B50, 0x2B55,
            0x1F000...0x1FAFF:
            return true
        default: return false
        }
    }
}
