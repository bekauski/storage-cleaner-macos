import Testing

@testable import StorageCore

@Suite("Bundle identifier matching")
struct AppMatchingTests {
    private let index = BundleIdentifierIndex(identifiers: ["com.vendor.App", "com.other.tool.helper"])

    @Test(
        "Identifiers related to installed apps are in use",
        arguments: [
            "com.vendor.app",
            "COM.Vendor.App",
            "com.vendor.app.helper",
            "com.vendor.app.ShipIt",
            "com.other.tool",
            "com.other.tool.agent",
            "com.apple.Safari",
            "group.com.apple.notes",
        ])
    func inUse(identifier: String) {
        #expect(index.isInUse(identifier))
    }

    @Test(
        "Unrelated identifiers are not in use",
        arguments: [
            "com.vendor.otherapp", "com.unknown.app", "org.example.tool",
        ])
    func notInUse(identifier: String) {
        #expect(!index.isInUse(identifier))
    }

    @Test("Recognises reverse-DNS names")
    func looksLikeIdentifier() {
        #expect(BundleIdentifierIndex.looksLikeIdentifier("com.vendor.app"))
        #expect(BundleIdentifierIndex.looksLikeIdentifier("md.obsidian"))
        #expect(BundleIdentifierIndex.looksLikeIdentifier("com.vendor.my-app_2"))
        #expect(!BundleIdentifierIndex.looksLikeIdentifier("Google"))
        #expect(!BundleIdentifierIndex.looksLikeIdentifier("1password.app"))
        #expect(!BundleIdentifierIndex.looksLikeIdentifier("com..app"))
        #expect(!BundleIdentifierIndex.looksLikeIdentifier("com.vendor app"))
        #expect(!BundleIdentifierIndex.looksLikeIdentifier("verylongprefix.app"))
    }

    @Test(
        "Extracts the identifier a Library entry is named after",
        arguments: [
            ("com.vendor.app", false, "com.vendor.app"),
            ("com.vendor.app.savedState", false, "com.vendor.app"),
            ("com.vendor.app.binarycookies", false, "com.vendor.app"),
            ("group.com.vendor.shared", true, "com.vendor.shared"),
            ("ABCDE12345.com.vendor.app", true, "com.vendor.app"),
        ] as [(String, Bool, String)])
    func leftoverIdentifier(name: String, isGroupContainer: Bool, expected: String) {
        #expect(Finders.leftoverIdentifier(name, isGroupContainer: isGroupContainer) == expected)
    }

    @Test(
        "Ignores names that are too ambiguous",
        arguments: [
            ("md.obsidian", false), ("Google", false), ("UBF8T346G9.Office", true), ("shared", true),
        ] as [(String, Bool)])
    func ambiguousLeftovers(name: String, isGroupContainer: Bool) {
        #expect(Finders.leftoverIdentifier(name, isGroupContainer: isGroupContainer) == nil)
    }
}
