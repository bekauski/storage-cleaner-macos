import Foundation
import Testing

@testable import StorageCore

@Suite("DirectoryReader")
struct DirectoryReaderTests {
    @Test("Reports kind and allocated size of each entry")
    func entryAttributes() throws {
        let folder = try TemporaryDirectory()
        let file = try folder.file("data.bin", size: 300_000)
        try folder.directory("child")
        try folder.symlink("link", to: file)

        var entries: [String: (kind: EntryKind, size: Int64)] = [:]
        try DirectoryReader.forEachEntry(atPath: folder.path) { entry in
            entries[entry.name] = (entry.kind, entry.allocatedSize)
        }

        #expect(entries.count == 3)
        #expect(entries["data.bin"]?.kind == .file)
        #expect(entries["data.bin"]?.size == allocatedBytes(file))
        #expect(entries["child"]?.kind == .directory)
        #expect(entries["link"]?.kind == .symlink)
    }

    @Test("Reads folders larger than one getattrlistbulk batch")
    func manyEntries() throws {
        let folder = try TemporaryDirectory()
        let count = 6_000
        for index in 0..<count {
            FileManager.default.createFile(atPath: folder.path("file-\(index)"), contents: nil)
        }

        var names = Set<String>()
        try DirectoryReader.forEachEntry(atPath: folder.path) { names.insert($0.name) }

        #expect(names.count == count)
        #expect(names.contains("file-0") && names.contains("file-\(count - 1)"))
    }

    @Test("Decodes non-ASCII names", arguments: ["Résumé.pdf", "日本語のファイル", "emoji 😀.txt", ".hidden"])
    func unicodeNames(name: String) throws {
        let folder = try TemporaryDirectory()
        try folder.file(name)

        var found: [String] = []
        var hidden: [Bool] = []
        try DirectoryReader.forEachEntry(atPath: folder.path) { entry in
            found.append(entry.name)
            hidden.append(entry.isHidden)
        }

        #expect(found == [name])
        #expect(hidden == [name.hasPrefix(".")])
    }

    @Test("Throws a descriptive error for a missing folder")
    func missingFolder() {
        #expect(throws: DirectoryReadError.self) {
            try DirectoryReader.forEachEntry(atPath: "/nonexistent-\(UUID().uuidString)") { _ in }
        }
    }

    @Test("Flags permission errors")
    func permissionDenied() throws {
        let folder = try TemporaryDirectory()
        let locked = try folder.directory("locked")
        chmod(locked, 0)
        defer { chmod(locked, 0o755) }

        do {
            try DirectoryReader.forEachEntry(atPath: locked) { _ in }
            Issue.record("Reading a folder without permissions should fail")
        } catch {
            #expect(error.isPermissionDenied)
            #expect(error.path == locked)
        }
    }
}
