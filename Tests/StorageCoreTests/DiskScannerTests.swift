import Foundation
import Testing

@testable import StorageCore

@Suite("DiskScanner")
struct DiskScannerTests {
    private let large = 400_000
    private let small = 10_000

    @Test("Totals match the allocated size of every file")
    func totals() async throws {
        let folder = try TemporaryDirectory()
        let files = [
            try folder.file("a/big.bin", size: large),
            try folder.file("a/small-1.txt", size: small),
            try folder.file("a/b/small-2.txt", size: small),
            try folder.file("top.bin", size: large * 2),
        ]

        let result = try await DiskScanner.scan(path: folder.path)

        #expect(result.root.size == files.reduce(0) { $0 + allocatedBytes($1) })
        #expect(result.root.fileCount == 4)
        #expect(result.fileCount == 4)
        #expect(result.directoryCount == 3)
        #expect(!result.wasCancelled)
    }

    @Test("Keeps large files as nodes and summarises small ones per folder")
    func looseFiles() async throws {
        let folder = try TemporaryDirectory()
        let big = try folder.file("big.bin", size: large)
        let smallFiles = try (0..<3).map { try folder.file("small-\($0).txt", size: small) }

        let root = try await DiskScanner.scan(path: folder.path).root

        #expect(root.children.map(\.name) == ["big.bin"])
        #expect(root.children.first?.size == allocatedBytes(big))
        #expect(root.looseFileCount == 3)
        #expect(root.looseFileSize == smallFiles.reduce(0) { $0 + allocatedBytes($1) })
    }

    @Test("Sorts children by size, largest first")
    func childrenSorted() async throws {
        let folder = try TemporaryDirectory()
        try folder.file("medium/file.bin", size: large * 2)
        try folder.file("largest.bin", size: large * 3)
        try folder.file("smallest/file.bin", size: large)

        let root = try await DiskScanner.scan(path: folder.path).root

        #expect(root.children.map(\.name) == ["largest.bin", "medium", "smallest"])
        #expect(root.children.map(\.size) == root.children.map(\.size).sorted(by: >))
    }

    @Test("Counts a file with several hard links once")
    func hardLinks() async throws {
        let folder = try TemporaryDirectory()
        let original = try folder.file("one/data.bin", size: large)
        try folder.directory("two")
        try folder.hardLink("two/data.bin", to: original)

        let root = try await DiskScanner.scan(path: folder.path).root

        #expect(root.size == allocatedBytes(original))
    }

    @Test("Does not follow symbolic links")
    func symlinksNotFollowed() async throws {
        let outside = try TemporaryDirectory()
        let bigFile = try outside.file("big.bin", size: large * 4)
        let folder = try TemporaryDirectory()
        try folder.symlink("file-link", to: bigFile)
        try folder.symlink("folder-link", to: outside.path)

        let result = try await DiskScanner.scan(path: folder.path)

        #expect(result.root.size < Int64(large))
        #expect(result.directoryCount == 1)
    }

    @Test("Marks unreadable folders instead of failing")
    func unreadableFolder() async throws {
        let folder = try TemporaryDirectory()
        let locked = try folder.directory("locked")
        try folder.file("readable.bin", size: large)
        chmod(locked, 0)
        defer { chmod(locked, 0o755) }

        let result = try await DiskScanner.scan(path: folder.path)

        #expect(result.inaccessibleCount == 1)
        #expect(result.root.child(named: "locked")?.isReadable == false)
        #expect(result.root.child(named: "readable.bin") != nil)
    }

    @Test("Stops when cancelled")
    func cancellation() async throws {
        let folder = try TemporaryDirectory()
        try folder.file("a/b/c.bin", size: large)
        let progress = ScanProgress()
        progress.cancel()

        let result = try await DiskScanner.scan(path: folder.path, progress: progress)

        #expect(result.wasCancelled)
        #expect(result.root.size == 0)
    }

    @Test("Fails when the folder cannot be read")
    func missingRoot() async {
        await #expect(throws: DirectoryReadError.self) {
            try await DiskScanner.scan(path: "/nonexistent-\(UUID().uuidString)")
        }
    }
}
