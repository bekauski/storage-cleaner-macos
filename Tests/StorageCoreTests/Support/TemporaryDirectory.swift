import Darwin
import Foundation

final class TemporaryDirectory {
    let path: String

    init() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("StorageCoreTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        path = try Self.realPath(url.path)
    }

    deinit {
        try? FileManager.default.removeItem(atPath: path)
    }

    func path(_ relative: String) -> String { path + "/" + relative }

    @discardableResult
    func directory(_ relative: String) throws -> String {
        let directory = path(relative)
        try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        return directory
    }

    @discardableResult
    func file(_ relative: String, size: Int = 0) throws -> String {
        let file = path(relative)
        try FileManager.default.createDirectory(
            atPath: (file as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
        try Data(repeating: 0xA5, count: size).write(to: URL(fileURLWithPath: file))
        return file
    }

    @discardableResult
    func symlink(_ relative: String, to destination: String) throws -> String {
        let link = path(relative)
        try FileManager.default.createSymbolicLink(atPath: link, withDestinationPath: destination)
        return link
    }

    @discardableResult
    func hardLink(_ relative: String, to existing: String) throws -> String {
        let link = path(relative)
        try FileManager.default.linkItem(atPath: existing, toPath: link)
        return link
    }

    func setModificationDate(_ date: Date, of relative: String) throws {
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: path(relative))
    }

    private static func realPath(_ path: String) throws -> String {
        guard let resolved = realpath(path, nil) else { throw CocoaError(.fileNoSuchFile) }
        defer { free(resolved) }
        return String(cString: resolved)
    }
}

func allocatedBytes(_ path: String) -> Int64 {
    var info = stat()
    guard lstat(path, &info) == 0 else { return 0 }
    return Int64(info.st_blocks) * 512
}
