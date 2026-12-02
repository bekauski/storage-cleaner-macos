public enum RemovalMode: Sendable {
    case moveToTrash
    case deletePermanently
}

public struct RemovalTarget: Sendable {
    public let path: String
    public let size: Int64

    public init(path: String, size: Int64) {
        self.path = path
        self.size = size
    }
}

public struct RemovalFailure: Identifiable, Sendable {
    public let path: String
    public let reason: String
    public var id: String { path }

    public init(path: String, reason: String) {
        self.path = path
        self.reason = reason
    }
}

public struct RemovalReport: Sendable {
    public var removedPaths: [String]
    public var removedBytes: Int64
    public var failures: [RemovalFailure]

    public init(removedPaths: [String] = [], removedBytes: Int64 = 0, failures: [RemovalFailure] = []) {
        self.removedPaths = removedPaths
        self.removedBytes = removedBytes
        self.failures = failures
    }
}
