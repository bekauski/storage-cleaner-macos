import Foundation
import Testing

@testable import StorageCore

@Suite("SafetyGuard and FileRemover")
struct SafetyGuardTests {
    private static let home = "/Users/tester"

    @Test(
        "Refuses essential and protected locations",
        arguments: [
            "/", "/System", "/System/Library/Fonts", "/usr/bin/ls", "/Applications", "/Library", "/private/var/folders",
            "/Users/tester", "/Users/tester/", "/Users/tester/Library", "/Users/tester/Library/Caches",
            "/Users/tester/Documents", "/Users/tester/Downloads", "/Users/tester/Library/Application Support",
            "/Users/tester/Library/Keychains/login.keychain-db", "/Users/tester/Library/Mail/V10",
            "/Users/tester/.ssh/id_ed25519", "/var/db/receipts", "/private/var/vm/sleepimage", "/tmp",
            "/System/Volumes/Data/Users/tester/Library",
        ])
    func refuses(path: String) {
        #expect(SafetyGuard.refusalReason(for: path, home: Self.home) != nil)
    }

    @Test(
        "Refuses relative paths and dot components",
        arguments: [
            "Library/Caches", "/Users/tester/Library/Caches/../Keychains", "/Users/tester/./Library",
        ])
    func refusesAmbiguousPaths(path: String) {
        #expect(SafetyGuard.refusalReason(for: path, home: Self.home) != nil)
    }

    @Test(
        "Allows ordinary cleanup targets",
        arguments: [
            "/Users/tester/Library/Caches/com.example.app",
            "/Users/tester/Library/Application Support/Code/CachedData",
            "/Users/tester/Projects/site/node_modules",
            "/Users/tester/Library/MailDrop",
            "/private/var/folders/ab/xyz/T/old.tmp",
            "/var/folders/ab/xyz/T/old.tmp",
            "/System/Volumes/Data/Users/tester/.npm/_cacache",
        ])
    func allows(path: String) {
        #expect(SafetyGuard.refusalReason(for: path, home: Self.home) == nil)
    }

    @Test("Deletes files and reports freed bytes")
    func deletesPermanently() async throws {
        let folder = try TemporaryDirectory()
        let file = try folder.file("cache/blob.bin", size: 50_000)
        let directory = try folder.directory("cache")
        let missing = folder.path("already-gone")

        let report = await FileRemover.remove(
            [RemovalTarget(path: directory, size: 50_000), RemovalTarget(path: missing, size: 10)],
            mode: .deletePermanently)

        #expect(report.failures.isEmpty)
        #expect(Set(report.removedPaths) == [directory, missing])
        #expect(report.removedBytes == 50_010)
        #expect(!FileManager.default.fileExists(atPath: file))
    }

    @Test("Never deletes a protected folder, whatever is selected")
    func refusesProtectedTarget() async {
        let library = NSHomeDirectory() + "/Library"

        let report = await FileRemover.remove([RemovalTarget(path: library, size: 1)], mode: .deletePermanently)

        #expect(report.removedPaths.isEmpty)
        #expect(report.failures.map(\.path) == [library])
        #expect(FileManager.default.fileExists(atPath: library))
    }
}
