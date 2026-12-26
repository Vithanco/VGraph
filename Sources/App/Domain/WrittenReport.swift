public struct WrittenReport: Hashable, Sendable {
    public struct Picture: Hashable, Sendable {
        public let name: String
        public let rendered: String
    }

    public let text: String
    public let pictures: [Picture]
}
