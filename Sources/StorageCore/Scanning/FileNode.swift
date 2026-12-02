import Foundation

public final class FileNode: Identifiable, @unchecked Sendable {
    public enum Kind: UInt8, Sendable {
        case directory
        case file
        case unaccounted
    }

    public let name: String
    public let kind: Kind
    public private(set) weak var parent: FileNode?
    public internal(set) var size: Int64
    public internal(set) var fileCount: Int
    public let modificationTime: Int
    public internal(set) var children: [FileNode] = []
    public internal(set) var looseFileSize: Int64 = 0
    public internal(set) var looseFileCount: Int = 0
    public internal(set) var isReadable = true

    init(name: String, kind: Kind, parent: FileNode?, size: Int64 = 0, fileCount: Int = 0, modificationTime: Int = 0) {
        self.name = name
        self.kind = kind
        self.parent = parent
        self.size = size
        self.fileCount = fileCount
        self.modificationTime = modificationTime
    }

    public var isDirectory: Bool { kind == .directory }
    public var isRoot: Bool { parent == nil }

    public var modificationDate: Date? {
        modificationTime > 0 ? Date(timeIntervalSince1970: TimeInterval(modificationTime)) : nil
    }

    public var path: String {
        guard let parent else { return name }
        return PathUtilities.join(parent.path, name)
    }

    public var url: URL { URL(fileURLWithPath: path, isDirectory: isDirectory) }

    public var ancestors: [FileNode] {
        var chain: [FileNode] = []
        var node = parent
        while let current = node {
            chain.append(current)
            node = current.parent
        }
        return chain.reversed()
    }

    public var fractionOfParent: Double {
        guard let parent, parent.size > 0 else { return 1 }
        return Double(size) / Double(parent.size)
    }

    public func child(named name: String) -> FileNode? {
        children.first { $0.name == name }
    }

    public func remove(_ child: FileNode) {
        guard let index = children.firstIndex(where: { $0 === child }) else { return }
        children.remove(at: index)
        child.parent = nil
        var node: FileNode? = self
        while let current = node {
            current.size -= child.size
            current.fileCount -= child.fileCount
            node = current.parent
        }
    }

    public func addUnaccountedSpace(_ bytes: Int64, name: String) {
        guard bytes > 0, isRoot else { return }
        let node = FileNode(name: name, kind: .unaccounted, parent: self, size: bytes)
        children.append(node)
        size += bytes
        children.sort { $0.size > $1.size }
    }

    func finalizeTotals() {
        guard kind == .directory else { return }
        var total = looseFileSize
        var files = looseFileCount
        for child in children {
            child.finalizeTotals()
            total += child.size
            files += child.fileCount
        }
        size = total
        fileCount = files
        children.sort { $0.size > $1.size }
    }

    func appendChild(_ child: FileNode) { children.append(child) }
}
