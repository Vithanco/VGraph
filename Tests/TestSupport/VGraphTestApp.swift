import App
import Testing
import VGraph

public typealias VGraphTestApp = VGraphApplication<NativePorts<FailingOnGraphvizMessages, NullImages>>

/// VGraph writes the DOT, so a complaint from Graphviz means the exporter got
/// something wrong, even where the diagram still draws.
public struct FailingOnGraphvizMessages: VForLogMessages {
    public init() {}
    public func log(_ message: String) {}
    public func warn(_ message: String) {
        guard message.hasPrefix("[Graphviz") else { return }
        Issue.record(Comment(rawValue: message))
    }
}

extension VGraphTestApp {
    public init() {
        self.init(ports: NativePorts(logger: FailingOnGraphvizMessages()))
    }
}
