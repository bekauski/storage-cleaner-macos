struct ProjectArtifactFinder {
    private struct Pattern: Sendable {
        let label: String
        let matches: @Sendable (_ siblings: Set<String>, _ path: String) -> Bool
    }

    private static func sibling(_ markers: String...) -> @Sendable (Set<String>, String) -> Bool {
        { siblings, _ in markers.contains(where: siblings.contains) }
    }

    private static let patterns: [String: Pattern] = [
        "node_modules": Pattern(label: "npm packages", matches: sibling("package.json")),
        "Pods": Pattern(label: "CocoaPods", matches: sibling("Podfile")),
        ".build": Pattern(label: "Swift build", matches: sibling("Package.swift")),
        "target": Pattern(label: "Rust/Maven build", matches: sibling("Cargo.toml", "pom.xml")),
        "build": Pattern(
            label: "Gradle/Flutter build", matches: sibling("build.gradle", "build.gradle.kts", "pubspec.yaml")),
        ".gradle": Pattern(
            label: "Gradle project cache",
            matches: sibling("build.gradle", "build.gradle.kts", "settings.gradle", "settings.gradle.kts")),
        ".dart_tool": Pattern(label: "Dart tool cache", matches: sibling("pubspec.yaml")),
        ".next": Pattern(label: "Next.js build", matches: sibling("package.json")),
        ".nuxt": Pattern(label: "Nuxt build", matches: sibling("package.json")),
        ".turbo": Pattern(label: "Turborepo cache", matches: sibling("package.json")),
        ".parcel-cache": Pattern(label: "Parcel cache", matches: sibling("package.json")),
        ".svelte-kit": Pattern(label: "SvelteKit build", matches: sibling("package.json")),
        ".angular": Pattern(label: "Angular cache", matches: sibling("angular.json")),
        "DerivedData": Pattern(label: "Xcode build data") { _, _ in true },
        "venv": Pattern(label: "Python virtual env") { _, path in DiskUsage.exists(atPath: path + "/pyvenv.cfg") },
        ".venv": Pattern(label: "Python virtual env") { _, path in DiskUsage.exists(atPath: path + "/pyvenv.cfg") },
        "Library": Pattern(label: "Unity cache") { siblings, _ in
            siblings.contains("Assets") && siblings.contains("ProjectSettings")
        },
    ]

    private static let skippedAtHome: Set<String> = [
        "Library", "Applications", "Pictures", "Music", "Movies", "Public",
    ]
    private static let packageExtensions = [
        ".app", ".photoslibrary", ".musiclibrary", ".fcpbundle", ".xcarchive", ".framework", ".bundle", ".xcodeproj",
        ".xcworkspace",
    ]

    let context: CleanupContext
    var maxDepth = 7
    var inactivityDays = 30

    func find() -> [CleanupCandidate] {
        var found: [CleanupCandidate] = []
        var pending: [(path: String, depth: Int, modificationTime: Int)] = [(context.home, 0, 0)]
        while let (directory, depth, directoryTime) = pending.popLast() {
            let entries = DiskUsage.entries(atPath: directory)
            let names = Set(entries.map(\.name))
            let gitTime = entries.first { $0.name == ".git" }?.modificationTime ?? 0

            for entry in entries where entry.kind == .directory && !entry.isMountPoint {
                let path = PathUtilities.join(directory, entry.name)
                if depth > 0, let pattern = Self.patterns[entry.name], pattern.matches(names, path) {
                    let lastActivity = max(directoryTime, entry.modificationTime, gitTime)
                    found.append(
                        CleanupCandidate(
                            path: path,
                            title: "\(PathUtilities.lastComponent(of: directory)) › \(entry.name)",
                            detail: "\(pattern.label) · \(PathUtilities.abbreviated(directory))",
                            modificationTime: lastActivity,
                            isRecommended: context.isOlder(lastActivity, thanDays: inactivityDays)
                        ))
                    continue
                }
                let skip =
                    entry.isHidden
                    || (depth == 0 && Self.skippedAtHome.contains(entry.name))
                    || Self.packageExtensions.contains(where: entry.name.hasSuffix)
                if !skip, depth < maxDepth {
                    pending.append((path, depth + 1, entry.modificationTime))
                }
            }
        }
        return found
    }
}
