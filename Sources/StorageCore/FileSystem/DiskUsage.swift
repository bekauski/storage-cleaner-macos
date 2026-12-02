import Darwin

public struct ListedEntry: Sendable, Hashable {
    public let name: String
    public let kind: EntryKind
    public let allocatedSize: Int64
    public let modificationTime: Int
    public let isMountPoint: Bool

    public var isHidden: Bool { name.hasPrefix(".") }
}

public enum DiskUsage {
    public static func allocatedSize(atPath path: String) -> Int64 {
        var info = stat()
        guard lstat(path, &info) == 0 else { return 0 }
        guard info.st_mode & S_IFMT == S_IFDIR else { return Int64(info.st_blocks) * 512 }

        let buffer = UnsafeMutableRawBufferPointer.allocate(byteCount: 64 * 1024, alignment: 16)
        defer { buffer.deallocate() }
        var total: Int64 = 0
        var seenHardLinks = Set<UInt64>()
        var pending = [path]
        while let directory = pending.popLast() {
            try? DirectoryReader.forEachEntry(atPath: directory, buffer: buffer) { entry in
                switch entry.kind {
                case .directory:
                    if !entry.isMountPoint { pending.append(PathUtilities.join(directory, entry.name)) }
                default:
                    if entry.linkCount > 1, !seenHardLinks.insert(entry.fileID).inserted { return }
                    total += entry.allocatedSize
                }
            }
        }
        return total
    }

    public static func allocatedSizes(ofPaths paths: [String]) async -> [Int64] {
        await Parallel.map(paths) { allocatedSize(atPath: $0) }
    }

    public static func entries(atPath path: String) -> [ListedEntry] {
        var result: [ListedEntry] = []
        try? DirectoryReader.forEachEntry(atPath: path) { entry in
            result.append(
                ListedEntry(
                    name: entry.name,
                    kind: entry.kind,
                    allocatedSize: entry.allocatedSize,
                    modificationTime: entry.modificationTime,
                    isMountPoint: entry.isMountPoint
                ))
        }
        return result
    }

    public static func modificationTime(atPath path: String) -> Int {
        var info = stat()
        guard lstat(path, &info) == 0 else { return 0 }
        return info.st_mtimespec.tv_sec
    }

    public static func isDirectory(atPath path: String) -> Bool {
        var info = stat()
        return lstat(path, &info) == 0 && info.st_mode & S_IFMT == S_IFDIR
    }

    public static func exists(atPath path: String) -> Bool {
        var info = stat()
        return lstat(path, &info) == 0
    }
}
