/// All text is literal: only the writer escapes (ADR-0045).
public struct Report {
    public let title: String
    public let blocks: [Block]

    public init(title: String, blocks: [Block]) {
        self.title = title
        self.blocks = blocks
    }

    public var figures: [Figure] { blocks.flatMap { $0.figures } }
}

extension Report {
    public indirect enum Block {
        case section(String, [Block])
        case paragraph([Run])
        case list([Entry])
        case table(header: [String], rows: [[[Run]]])
        case figure(Figure)

        public static func table<Element>(of elements: [Element], _ columns: [Column<Element>]) -> Block {
            .table(
                header: columns.map { $0.title },
                rows: elements.map { element in columns.map { $0.cell(element) } })
        }

        fileprivate var figures: [Figure] {
            switch self {
            case .section(_, let blocks): return blocks.flatMap { $0.figures }
            case .figure(let figure): return [figure]
            case .paragraph, .list, .table: return []
            }
        }
    }

    public enum Run: Hashable, Sendable {
        case plain(String)
        case strong(String)
        case link(String, url: String)
    }

    public struct Entry: Hashable, Sendable {
        public let text: [Run]
        public let entries: [Entry]

        public init(_ text: [Run], _ entries: [Entry] = []) {
            self.text = text
            self.entries = entries
        }
    }

    public struct Column<Element> {
        public let title: String
        public let cell: (Element) -> [Run]

        public init(_ title: String, cell: @escaping (Element) -> [Run]) {
            self.title = title
            self.cell = cell
        }
    }

    public struct Figure {
        public let caption: String
        /// Drawn as given, so any view is already applied (`displaying(view:)`).
        public let graph: VGraph

        public init(caption: String, graph: VGraph) {
            self.caption = caption
            self.graph = graph
        }
    }
}
