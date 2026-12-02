import Foundation
import Synchronization

public struct ScanOptions: Sendable {
    public var staysOnVolume = true
    public var fileNodeThreshold: Int64 = 256 * 1024
    public var workerCount = max(4, ProcessInfo.processInfo.activeProcessorCount)

    public init() {}
}

public struct ScanResult: Sendable {
    public let root: FileNode
    public let fileCount: Int
    public let directoryCount: Int
    public let inaccessibleCount: Int
    public let duration: Duration
    public let wasCancelled: Bool
}

public enum DiskScanner {
    public static func scan(
        path: String,
        options: ScanOptions = ScanOptions(),
        progress: ScanProgress = ScanProgress()
    ) async throws(DirectoryReadError) -> ScanResult {
        let rootPath = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        try DirectoryReader.forEachEntry(atPath: rootPath) { _ in }

        let start = ContinuousClock.now
        let root = FileNode(name: rootPath, kind: .directory, parent: nil)
        let queue = WorkQueue(initial: [ScanJob(node: root, path: rootPath)])
        let hardLinks = HardLinkRegistry()

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let group = DispatchGroup()
            for _ in 0..<max(1, options.workerCount) {
                DispatchQueue.global(qos: .userInitiated).async(group: group) {
                    let worker = ScanWorker(options: options, progress: progress, hardLinks: hardLinks)
                    worker.run(queue)
                }
            }
            group.notify(queue: .global(qos: .userInitiated)) { continuation.resume() }
        }

        root.finalizeTotals()
        let counters = progress.snapshot()
        return ScanResult(
            root: root,
            fileCount: counters.files,
            directoryCount: counters.directories,
            inaccessibleCount: counters.inaccessible,
            duration: ContinuousClock.now - start,
            wasCancelled: progress.isCancelled
        )
    }
}

private struct ScanJob: @unchecked Sendable {
    let node: FileNode
    let path: String
}

private struct ScanWorker {
    let options: ScanOptions
    let progress: ScanProgress
    let hardLinks: HardLinkRegistry

    func run(_ queue: WorkQueue<ScanJob>) {
        let buffer = UnsafeMutableRawBufferPointer.allocate(
            byteCount: DirectoryReader.recommendedBufferSize, alignment: 16)
        defer { buffer.deallocate() }
        while let job = queue.next() {
            let subdirectories = progress.isCancelled ? [] : read(job, buffer: buffer)
            queue.finish(adding: subdirectories)
        }
    }

    private func read(_ job: ScanJob, buffer: UnsafeMutableRawBufferPointer) -> [ScanJob] {
        let node = job.node
        var subdirectories: [ScanJob] = []
        var fileCount = 0
        var byteCount: Int64 = 0
        var looseSize: Int64 = 0
        var looseCount = 0

        do {
            try DirectoryReader.forEachEntry(atPath: job.path, buffer: buffer) { entry in
                if entry.kind == .directory {
                    if options.staysOnVolume && entry.isMountPoint { return }
                    let child = FileNode(
                        name: entry.name, kind: .directory, parent: node,
                        modificationTime: entry.modificationTime)
                    node.appendChild(child)
                    subdirectories.append(ScanJob(node: child, path: PathUtilities.join(job.path, child.name)))
                    return
                }
                var size = entry.allocatedSize
                if entry.linkCount > 1, entry.kind == .file, !hardLinks.insert(entry.fileID) {
                    size = 0
                }
                fileCount += 1
                byteCount += size
                if size >= options.fileNodeThreshold {
                    node.appendChild(
                        FileNode(
                            name: entry.name, kind: .file, parent: node,
                            size: size, fileCount: 1, modificationTime: entry.modificationTime))
                } else {
                    looseSize += size
                    looseCount += 1
                }
            }
        } catch {
            node.isReadable = false
            progress.recordInaccessible()
        }

        node.looseFileSize = looseSize
        node.looseFileCount = looseCount
        progress.recordDirectory(path: job.path, files: fileCount, bytes: byteCount)
        return subdirectories
    }
}

private final class HardLinkRegistry: Sendable {
    private let seen = Mutex(Set<UInt64>())

    func insert(_ fileID: UInt64) -> Bool {
        seen.withLock { $0.insert(fileID).inserted }
    }
}
