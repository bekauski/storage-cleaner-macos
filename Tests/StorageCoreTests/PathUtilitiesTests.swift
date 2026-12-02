import Testing

@testable import StorageCore

@Suite("PathUtilities")
struct PathUtilitiesTests {
    @Test("Maps data volume paths to user-facing paths")
    func canonical() {
        #expect(PathUtilities.canonical("/System/Volumes/Data") == "/")
        #expect(PathUtilities.canonical("/System/Volumes/Data/Users/me") == "/Users/me")
        #expect(PathUtilities.canonical("/System/Volumes/DataX/file") == "/System/Volumes/DataX/file")
        #expect(PathUtilities.canonical("/Users/me") == "/Users/me")
    }

    @Test("Checks containment on component boundaries")
    func isPathInside() {
        #expect(PathUtilities.isPath("/Users/a", inside: "/Users/a"))
        #expect(PathUtilities.isPath("/Users/a/b", inside: "/Users/a"))
        #expect(PathUtilities.isPath("/Users/a/b", inside: "/Users/a/"))
        #expect(!PathUtilities.isPath("/Users/ab", inside: "/Users/a"))
        #expect(PathUtilities.isPath("/anything", inside: "/"))
    }

    @Test("Splits and joins paths")
    func components() {
        #expect(PathUtilities.parent(of: "/a/b") == "/a")
        #expect(PathUtilities.parent(of: "/a") == "/")
        #expect(PathUtilities.lastComponent(of: "/a/b.txt") == "b.txt")
        #expect(PathUtilities.join("/", "x") == "/x")
        #expect(PathUtilities.join("/a", "x") == "/a/x")
    }
}
