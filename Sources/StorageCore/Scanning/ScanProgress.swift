import Synchronization

public final class ScanProgress: Sendable {
    public struct Snapshot: Sendable {
        public let files: Int
        public let directories: Int
        public let bytes: Int64
        public let inaccessible: Int
        public let currentPath: String
    }

    private let files = Atomic<Int>(0)
    private let directories = Atomic<Int>(0)
    private let bytes = Atomic<Int64>(0)
    private let inaccessible = Atomic<Int>(0)
    private let cancelled = Atomic<Bool>(false)
    private let currentPath = Mutex<String>("")

    public init() {}

    public var isCancelled: Bool { cancelled.load(ordering: .relaxed) }

    public func cancel() { cancelled.store(true, ordering: .relaxed) }

    public func snapshot() -> Snapshot {
        Snapshot(
            files: files.load(ordering: .relaxed),
            directories: directories.load(ordering: .relaxed),
            bytes: bytes.load(ordering: .relaxed),
            inaccessible: inaccessible.load(ordering: .relaxed),
            currentPath: currentPath.withLock { $0 }
        )
    }

    func recordDirectory(path: String, files fileCount: Int, bytes byteCount: Int64) {
        directories.add(1, ordering: .relaxed)
        files.add(fileCount, ordering: .relaxed)
        bytes.add(byteCount, ordering: .relaxed)
        _ = currentPath.withLockIfAvailable { $0 = path }
    }

    func recordInaccessible() { inaccessible.add(1, ordering: .relaxed) }
}
