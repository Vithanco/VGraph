/// Font family for use in node and edge text.
/// Limited to web-safe fonts that work across platforms.
public enum FontFamily: String, CaseIterable, VProtocol {
    case helvetica = "Helvetica"
    case arial = "Arial"
    case verdana = "Verdana"
    case times = "Times"
    case timesNewRoman = "Times New Roman"
    case courier = "Courier"
    case courierNew = "Courier New"
    case georgia = "Georgia"
    case dmSans = "DM Sans"

    public static let `default`: FontFamily = .dmSans

    /// In thousandths of an em.
    var averageWidth: Int {
        switch self {
        case .helvetica, .arial: return 550
        case .verdana: return 600
        case .times, .timesNewRoman: return 500
        case .courier, .courierNew: return 600
        case .georgia: return 520
        case .dmSans: return 540
        }
    }

    /// Only DM Sans is ever measured heavier than regular.
    func glyphWidths(weight: FontWeight) -> [UInt16]? {
        switch self {
        case .helvetica, .arial: return GlyphWidths.arial
        case .verdana: return GlyphWidths.verdana
        case .times, .timesNewRoman: return GlyphWidths.timesNewRoman
        case .courier, .courierNew: return nil
        case .georgia: return GlyphWidths.georgia
        case .dmSans:
            switch weight {
            case .regular: return GlyphWidths.dmSans
            case .medium: return GlyphWidths.dmSansMedium
            case .semibold: return GlyphWidths.dmSansSemibold
            case .bold: return GlyphWidths.dmSansBold
            }
        }
    }
}

public enum FontWeight: EnumAttributeType {
    case regular
    case medium
    case semibold
    case bold

    public var value: String {
        switch self {
        case .regular: return "regular"
        case .medium: return "medium"
        case .semibold: return "semibold"
        case .bold: return "bold"
        }
    }

    public var readableName: String { value }

    public static let typeName: String = "FontWeight"
}

public struct VFont: VProtocol, Identifiable, CustomStringConvertible {

    public var id: String {
        description
    }

    public let family: FontFamily
    public let size: Double

    public init(family: FontFamily = .default, size: Double) {
        self.family = family
        self.size = size
    }

    public var description: String {
        return "\(family.rawValue)-\(size)"
    }

    public static let defaultSize: Double = 11
    public static let `default` = VFont(family: .default, size: defaultSize)
}

extension VFont: AttributeType {
    public static var typeName: String {
        return "VFont"
    }

    public static func fromString(_ string: String) throws(VError) -> VFont {
        let parts = string.split(separator: ";", maxSplits: 1).map(String.init)

        if parts.count == 1 {
            // Just size, use default family
            guard let size = Double(parts[0]) else {
                throw VError.conversionError(from: string, to: typeName)
            }
            return VFont(family: .default, size: size)
        } else if parts.count == 2 {
            guard let family = FontFamily(rawValue: parts[0]) else {
                throw VError.conversionError(from: string, to: typeName)
            }
            guard let size = Double(parts[1]) else {
                throw VError.conversionError(from: string, to: typeName)
            }
            return VFont(family: family, size: size)
        }

        throw VError.conversionError(from: string, to: typeName)
    }

    public var asString: String {
        return "\(family.rawValue);\(size)"
    }
}

extension FontFamily: AttributeType {
    public static var typeName: String {
        return "FontFamily"
    }
    public static func fromString(_ string: String) throws(VError) -> FontFamily {
        guard let family = FontFamily(rawValue: string) else {
            throw VError.conversionError(from: string, to: typeName)
        }
        return family
    }

    public var asString: String {
        return rawValue
    }
}
