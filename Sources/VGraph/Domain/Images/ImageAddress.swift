/// Where an [[Image]] says it is found. A document can come from anyone, so one that
/// points out of its own folder has no address at all.
public enum ImageAddress: Hashable, Sendable {
    /// Relative to the folder of the document.
    case file(String)
    case web(String)

    public init?(_ written: String) {
        if written.lowercased().hasPrefix("https://") {
            guard let safe = VURL.safe(written) else { return nil }
            self = .web(safe)
            return
        }
        let steps = written.split(omittingEmptySubsequences: false) { $0 == "/" || $0 == "\\" }
        guard let first = steps.first, !first.isEmpty, !first.hasPrefix("~"), !written.contains(":"), !steps.contains("..") else {
            return nil
        }
        self = .file(written)
    }

    public var written: String {
        switch self {
        case .file(let path): return path
        case .web(let url): return url
        }
    }

    public var name: String {
        let path = written.prefix { $0 != "?" && $0 != "#" }
        return path.split { $0 == "/" || $0 == "\\" }.last.map { String($0) } ?? written
    }
}
