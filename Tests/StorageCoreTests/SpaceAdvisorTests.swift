import Foundation
import Testing

@testable import StorageCore

@Suite("Space advisor")
struct SpaceAdvisorTests {
    private let home = "/Users/me"
    private let support = "/Users/me/Library/Application Support"

    private func advice(_ path: String) -> SpaceAdvice? {
        SpaceAdvisor.advice(forPath: path, home: home)
    }

    @Test(
        "Well-known files get the right verdict and owner",
        arguments: [
            (
                "/System/Volumes/Data/Users/me/Library/Containers/com.docker.docker/Data/vms/0/data/Docker.raw",
                SpaceAdvice.Verdict.useOwner, "Docker Desktop"
            ),
            ("/Users/me/.colima/_lima/colima/datadisk", .useOwner, "Colima"),
            (
                "/Users/me/Library/Android/sdk/system-images/android-33/google_apis/arm64-v8a/system.img", .useOwner,
                "Android Studio"
            ),
            ("/Users/me/Library/Application Support/Claude/vm_bundles/claudevm.bundle/rootfs.img", .keep, "Claude"),
            ("/Users/me/Library/Application Support/Cursor/User/globalStorage/state.vscdb", .keep, "Cursor"),
            (
                "/Users/me/Library/Application Support/Cursor/snapshots/roots/me-60a4a8f1/objects/pack/pack-1.pack",
                .safe, "Cursor"
            ),
            ("/Users/me/Library/Application Support/Google/GoogleUpdater/crx_cache/899dc43a", .safe, "Google Updater"),
            ("/Users/me/Library/Unity/cache/npm/packages.unity.com/com.unity.x/package.tgz", .safe, "Unity"),
            ("/Users/me/Library/Android/sdk/emulator", .useOwner, "Android Studio"),
            ("/Users/me/Library/Application Support/Code/User/workspaceStorage/abc", .check, "VS Code"),
            ("/private/var/folders/pk/v9h4d0px0mj4/T", .keep, "macOS"),
        ])
    func knownFiles(path: String, verdict: SpaceAdvice.Verdict, owner: String) throws {
        let advice = try #require(advice(path))
        #expect(advice.verdict == verdict)
        #expect(advice.owner == owner)
        #expect(advice.isSpecific)
    }

    @Test(
        "Verdicts follow the location",
        arguments: [
            ("/Users/me/Library/Caches/com.example.app/data", SpaceAdvice.Verdict.safe),
            ("/Users/me/Library/Caches", .safe),
            ("/Users/me/Library/Containers/com.example.app/Data/Library/Caches/blob", .safe),
            ("/Users/me/Library/Logs/old.log", .safe),
            ("/Users/me/.cache/pip/wheels/x.whl", .safe),
            ("/Users/me/.cache/huggingface/hub/models--x/blobs/y", .check),
            ("/Users/me/Documents/report.pdf", .check),
            ("/Users/me/Movies", .check),
            ("/Users/me/Downloads/Xcode_16.xip", .safe),
            ("/Users/me/.Trash/Old.app", .safe),
            ("/Users/me/.Trash", .safe),
            ("/Users/me/Library/Application Support/SomeApp/data.bin", .useOwner),
            ("/Users/me/.toolchain/bin/big", .useOwner),
            ("/Applications/Xcode.app", .useOwner),
            ("/System/Library/Fonts/x.ttc", .keep),
            ("/System/Volumes/Data/private/var/folders/pk/v9h4d0px0mj4/T/installer.zip", .safe),
            ("/private/var/folders/pk/v9h4d0px0mj4/C/com.example.app/blob", .safe),
        ])
    func locations(path: String, verdict: SpaceAdvice.Verdict) {
        #expect(advice(path)?.verdict == verdict)
    }

    @Test("Files inside an app are never called disposable")
    func appBundles() throws {
        let bundled = try #require(advice("/Applications/Cursor.app/Contents/Resources/app/node_modules/x/index.node"))
        #expect(bundled.verdict == .keep)
        #expect(bundled.owner == "Cursor")

        let nested = try #require(advice("\(support)/Claude/claude-code/2.0/claude.app/Contents/MacOS/claude"))
        #expect(nested.verdict == .keep)
        #expect(nested.owner == "Claude")
    }

    @Test("Names the owner of app data from its Library folder")
    func libraryOwners() {
        #expect(advice("\(support)/SomeApp/data.bin")?.owner == "SomeApp")
        #expect(advice("/Users/me/Library/Containers/com.example.app/Data/x.db")?.owner == "com.example.app")
        #expect(advice("/Users/me/.toolchain/bin/big")?.owner == "toolchain")
    }

    @Test("Says nothing about places it doesn't know")
    func unknownLocations() {
        #expect(advice("/Volumes/External/movie.mov") == nil)
        #expect(advice("/") == nil)
    }

    @Test("Warns before deleting files that apps need")
    func removalWarning() throws {
        let vm = "\(support)/Claude/vm_bundles/claudevm.bundle/rootfs.img"
        let docker = "/Users/me/Library/Containers/com.docker.docker/Data/vms/0/data/Docker.raw"
        let cache = "/Users/me/Library/Caches/com.example.app"
        let document = "/Users/me/Documents/report.pdf"

        let single = try #require(SpaceAdvisor.removalWarning(forPaths: [vm, cache], home: home))
        #expect(single.hasPrefix("Deleting “rootfs.img” directly can break Claude."))

        let multiple = try #require(SpaceAdvisor.removalWarning(forPaths: [docker, vm, document], home: home))
        #expect(multiple.hasPrefix("2 of these items belong to apps (Claude, Docker Desktop)."))

        #expect(SpaceAdvisor.removalWarning(forPaths: [cache, document], home: home) == nil)
    }
}
