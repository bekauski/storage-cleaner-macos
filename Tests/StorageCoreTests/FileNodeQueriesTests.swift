import Testing

@testable import StorageCore

@Suite("FileNode queries and mutation")
struct FileNodeQueriesTests {
    private func makeTree(rootName: String = "/root") -> FileNode {
        let root = FileNode(name: rootName, kind: .directory, parent: nil)
        let library = folder("Library", in: root)
        let caches = folder("Caches", in: library)
        file("big.cache", size: 600, in: caches)
        file("small.cache", size: 50, in: caches)
        file("prefs.plist", size: 10, in: library)
        let modules = folder("node_modules", in: folder("app", in: folder("Projects", in: root)))
        file("a.js", size: 300, in: modules)
        file("b.js", size: 300, in: modules)
        file("movie.mov", size: 900, in: root)
        root.finalizeTotals()
        return root
    }

    @discardableResult
    private func folder(_ name: String, in parent: FileNode) -> FileNode {
        let node = FileNode(name: name, kind: .directory, parent: parent)
        parent.appendChild(node)
        return node
    }

    private func file(_ name: String, size: Int64, in parent: FileNode) {
        parent.appendChild(FileNode(name: name, kind: .file, parent: parent, size: size, fileCount: 1))
    }

    @Test("Folder totals include all descendants and children are sorted")
    func totals() {
        let root = makeTree()
        #expect(root.size == 2_160)
        #expect(root.fileCount == 6)
        #expect(root.children.map(\.name) == ["movie.mov", "Library", "Projects"])
        #expect(root.descendant(atPath: "/root/Library")?.size == 660)
    }

    @Test("Loose files count towards folder totals")
    func looseFiles() {
        let root = FileNode(name: "/root", kind: .directory, parent: nil)
        root.looseFileSize = 70
        root.looseFileCount = 7
        file("big", size: 500, in: root)
        root.finalizeTotals()
        #expect(root.size == 570)
        #expect(root.fileCount == 8)
    }

    @Test("Hotspots are the most specific nodes above the threshold")
    func hotspots() {
        let hotspots = makeTree().hotspots(minimumSize: 500, limit: 10)
        #expect(hotspots.first?.name == "movie.mov")
        #expect(Set(hotspots.map(\.name)) == ["movie.mov", "big.cache", "node_modules"])
        #expect(makeTree().hotspots(minimumSize: 500, limit: 2).count == 2)
    }

    @Test("Hotspots and large files ignore unaccounted space")
    func unaccountedSpaceIgnored() {
        let root = makeTree()
        root.addUnaccountedSpace(5_000, name: "Hidden")
        #expect(root.size == 7_160)
        #expect(root.children.first?.kind == .unaccounted)
        #expect(!root.hotspots(minimumSize: 500, limit: 10).contains { $0.kind == .unaccounted })
        #expect(!root.largeFiles(minimumSize: 100).contains { $0.kind == .unaccounted })
    }

    @Test("Large files are listed largest first")
    func largeFiles() {
        let files = makeTree().largeFiles(minimumSize: 300)
        #expect(files.map(\.name).prefix(2) == ["movie.mov", "big.cache"])
        #expect(Set(files.map(\.name)) == ["movie.mov", "big.cache", "a.js", "b.js"])
    }

    @Test("Finds descendants by path, respecting component boundaries")
    func descendant() {
        let root = makeTree()
        #expect(root.descendant(atPath: "/root/Projects/app/node_modules")?.size == 600)
        #expect(root.descendant(atPath: "/root") === root)
        #expect(root.descendant(atPath: "/root/missing") == nil)
        #expect(root.descendant(atPath: "/rootless/Library") == nil)
    }

    @Test("Treats data volume paths and user paths as the same")
    func dataVolumePaths() {
        let root = makeTree(rootName: "/System/Volumes/Data")
        #expect(root.descendant(atPath: "/Library/Caches/big.cache")?.size == 600)
        #expect(root.descendant(atPath: "/System/Volumes/Data/Projects/app")?.size == 600)
    }

    @Test("Removing a node updates every ancestor")
    func remove() throws {
        let root = makeTree()
        let modules = try #require(root.descendant(atPath: "/root/Projects/app/node_modules"))
        let app = try #require(modules.parent)

        app.remove(modules)

        #expect(modules.parent == nil)
        #expect(app.size == 0)
        #expect(root.descendant(atPath: "/root/Projects")?.size == 0)
        #expect(root.size == 1_560)
        #expect(root.fileCount == 4)
    }
}
