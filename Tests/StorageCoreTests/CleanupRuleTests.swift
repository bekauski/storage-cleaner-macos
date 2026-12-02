import Foundation
import Testing

@testable import StorageCore

@Suite("Cleanup rules")
struct CleanupRuleTests {
    private func context(home: String, daysFromNow days: Double = 0) -> CleanupContext {
        CleanupContext(
            home: home, installedIdentifiers: BundleIdentifierIndex(identifiers: []),
            now: Date.now.addingTimeInterval(days * 86_400))
    }

    @Test("Each path is claimed once and nested candidates are dropped")
    func removingOverlaps() {
        let lists: [[CleanupCandidate]] = [
            [CleanupCandidate(path: "/x/cache"), CleanupCandidate(path: "/p")],
            [
                CleanupCandidate(path: "/x/cache"), CleanupCandidate(path: "/x/cache/sub"),
                CleanupCandidate(path: "/y"), CleanupCandidate(path: "/pq"), CleanupCandidate(path: "/p/q"),
            ],
        ]

        let result = CleanupAnalyzer.removingOverlaps(lists).map { $0.map(\.path) }

        #expect(result == [["/x/cache", "/p"], ["/y", "/pq"]])
    }

    @Test("Finds build folders next to their project markers only")
    func projectArtifacts() throws {
        let home = try TemporaryDirectory()
        try home.file("Projects/web/package.json")
        try home.file("Projects/web/node_modules/left-pad/index.js", size: 1_000)
        try home.file("Projects/web/node_modules/inner/package.json")
        try home.directory("Projects/web/node_modules/inner/node_modules")
        try home.file("Projects/rust/Cargo.toml")
        try home.directory("Projects/rust/target/debug")
        try home.directory("Projects/no-marker/node_modules")
        try home.file(".hidden/app/package.json")
        try home.directory(".hidden/app/node_modules")
        try home.file("Library/app/package.json")
        try home.directory("Library/app/node_modules")
        try home.file("Projects/Tool.app/Contents/package.json")
        try home.directory("Projects/Tool.app/Contents/node_modules")

        let found = ProjectArtifactFinder(context: context(home: home.path)).find()

        #expect(Set(found.map(\.path)) == [home.path("Projects/web/node_modules"), home.path("Projects/rust/target")])
        #expect(found.allSatisfy { !$0.isRecommended })
    }

    @Test("Recommends artifacts of projects untouched for 30 days")
    func inactiveProjects() throws {
        let home = try TemporaryDirectory()
        try home.file("Projects/web/package.json")
        try home.directory("Projects/web/node_modules")

        let found = ProjectArtifactFinder(context: context(home: home.path, daysFromNow: 45)).find()

        #expect(found.map(\.isRecommended) == [true])
    }

    @Test(
        "Reads the project a workspace entry belongs to",
        arguments: [
            (#"{"folder": "file:///Users/me/Projects/site"}"#, "/Users/me/Projects/site"),
            (#"{"folder": "file:///Users/me/My%20Project"}"#, "/Users/me/My Project"),
            (#"{"workspace": "file:///Users/me/team.code-workspace"}"#, "/Users/me/team.code-workspace"),
        ])
    func workspaceProjectPath(json: String, expected: String) throws {
        let folder = try TemporaryDirectory()
        let file = folder.path("workspace.json")
        try Data(json.utf8).write(to: URL(fileURLWithPath: file))

        #expect(Finders.workspaceProjectPath(file) == expected)
    }

    @Test("Ignores remote and unreadable workspace entries")
    func remoteWorkspace() throws {
        let folder = try TemporaryDirectory()
        let file = folder.path("workspace.json")
        try Data(#"{"folder": "vscode-remote://ssh-remote+host/home/me"}"#.utf8).write(to: URL(fileURLWithPath: file))

        #expect(Finders.workspaceProjectPath(file) == nil)
        #expect(Finders.workspaceProjectPath(folder.path("missing.json")) == nil)
    }

    @Test("Flags workspace storage of deleted projects")
    func orphanedWorkspaces() throws {
        let home = try TemporaryDirectory()
        let existing = try home.directory("Projects/alive")
        let storage = "Library/Application Support/Code/User/workspaceStorage"
        try home.file("\(storage)/alive/workspace.json")
        try Data(#"{"folder": "file://\#(existing)"}"#.utf8)
            .write(to: URL(fileURLWithPath: home.path("\(storage)/alive/workspace.json")))
        try home.file("\(storage)/gone/workspace.json")
        try Data(#"{"folder": "file:///nonexistent/deleted-project"}"#.utf8)
            .write(to: URL(fileURLWithPath: home.path("\(storage)/gone/workspace.json")))

        let found = Finders.orphanedEditorWorkspaces(context: context(home: home.path))

        #expect(found.map(\.path) == [home.path("\(storage)/gone")])
    }

    @Test(
        "Strips the hash from DerivedData folder names",
        arguments: [
            ("MyApp-bxkqzgyvjgtkcxgpsqfmqhrdyjbd", "MyApp"),
            ("My-App-bxkqzgyvjgtkcxgpsqfmqhrdyjbd", "My-App"),
            ("NoHash", "NoHash"),
            ("Short-abc", "Short-abc"),
        ])
    func derivedDataProjectName(folder: String, expected: String) {
        #expect(Finders.projectName(fromDerivedDataFolder: folder) == expected)
    }

    @Test("Lists Cursor checkpoint stores and selects idle ones")
    func cursorCheckpoints() throws {
        let home = try TemporaryDirectory()
        let roots = "Library/Application Support/Cursor/snapshots/roots"
        try home.file("\(roots)/old-site-60a4a8f1/objects/pack/pack-1.pack", size: 1_000)
        try home.file("\(roots)/active-a90f05ec/objects/pack/pack-1.pack", size: 1_000)
        try home.file("\(roots)/stray-file")
        let longAgo = Date.now.addingTimeInterval(-60 * 86_400)
        for item in ["old-site-60a4a8f1/objects/pack", "old-site-60a4a8f1", "active-a90f05ec"] {
            try home.setModificationDate(longAgo, of: "\(roots)/\(item)")
        }

        let found = Finders.cursorCheckpoints(context: context(home: home.path)).sorted { $0.title < $1.title }

        #expect(found.map(\.title) == ["Cursor · active", "Cursor · old-site"])
        #expect(found.map(\.isRecommended) == [false, true])
    }

    @Test(
        "Strips the hash from checkpoint store names",
        arguments: [
            ("mini-rag-a90f05ec", "mini-rag"),
            ("me-60a4a8f1", "me"),
            ("no-hash-here", "no-hash-here"),
            ("plain", "plain"),
        ])
    func checkpointWorkspaceName(folder: String, expected: String) {
        #expect(Finders.checkpointWorkspaceName(folder) == expected)
    }

    @Test("Finds Unity's package cache and updater downloads")
    func cacheRules() throws {
        let home = try TemporaryDirectory()
        try home.file("Library/Unity/cache/npm/package.tgz", size: 1_000)
        try home.file("Library/Application Support/Google/GoogleUpdater/crx_cache/update", size: 1_000)
        let context = context(home: home.path)

        #expect(
            CleanupCatalog.packageManagerCaches.findCandidates(context).map(\.path) == [
                home.path("Library/Unity/cache")
            ])
        #expect(
            CleanupCatalog.appUpdateDownloads.findCandidates(context).map(\.path)
                == [home.path("Library/Application Support/Google/GoogleUpdater/crx_cache")])
    }
}
