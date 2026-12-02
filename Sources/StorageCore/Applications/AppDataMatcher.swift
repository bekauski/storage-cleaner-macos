import Foundation

struct AppDataMatcher {
    struct Location {
        let path: String
        let label: String
    }

    private struct Folder {
        let name: String
        let label: String
        let matchesNames: Bool
        let isGroupContainers: Bool

        init(_ name: String, _ label: String, matchesNames: Bool = false, isGroupContainers: Bool = false) {
            self.name = name
            self.label = label
            self.matchesNames = matchesNames
            self.isGroupContainers = isGroupContainers
        }
    }

    private static let folders = [
        Folder("Application Support", "Application Support", matchesNames: true),
        Folder("Containers", "Container"),
        Folder("Group Containers", "Group Container", isGroupContainers: true),
        Folder("Caches", "Cache", matchesNames: true),
        Folder("Logs", "Logs", matchesNames: true),
        Folder("HTTPStorages", "Web Storage"),
        Folder("WebKit", "WebKit Data"),
        Folder("Saved Application State", "Saved State"),
        Folder("Preferences", "Preferences"),
        Folder("Application Scripts", "Scripts"),
        Folder("Cookies", "Cookies"),
        Folder("LaunchAgents", "Launch Agent"),
    ]
    private static let strippedSuffixes = [".savedstate", ".plist", ".binarycookies"]

    private let library: [(folder: Folder, path: String, entries: [String])]

    init(home: String) {
        let libraryPath = PathUtilities.join(home, "Library")
        library = Self.folders.map { folder in
            let path = PathUtilities.join(libraryPath, folder.name)
            return (folder, path, DiskUsage.entries(atPath: path).map(\.name))
        }
    }

    func locations(for apps: [InstalledApp]) -> [[Location]] {
        var appsByIdentifier: [String: [Int]] = [:]
        var appsByAlias: [String: [Int]] = [:]
        for (index, app) in apps.enumerated() {
            if let id = app.bundleIdentifier?.lowercased() { appsByIdentifier[id, default: []].append(index) }
            guard !Self.isWebAppShortcut(app) else { continue }
            for alias in app.aliases { appsByAlias[alias, default: []].append(index) }
        }

        var result = Array(repeating: [Location](), count: apps.count)
        for (folder, folderPath, entries) in library {
            for entry in entries {
                var owners = Set<Int>()
                let key = Self.normalizedKey(entry)
                for candidate in Self.identifierCandidates(for: key, groupContainer: folder.isGroupContainers) {
                    owners.formUnion(appsByIdentifier[candidate] ?? [])
                }
                if folder.matchesNames { owners.formUnion(appsByAlias[key] ?? []) }
                if owners.count == 1, let owner = owners.first {
                    result[owner].append(Location(path: PathUtilities.join(folderPath, entry), label: folder.label))
                }
            }
        }
        return result
    }

    private static let webAppIdentifierMarkers = [
        ".chrome.app.", ".edgemac.app.", ".browser.app.", ".safari.webapp.", ".vivaldi.app.",
    ]

    static func isWebAppShortcut(_ app: InstalledApp) -> Bool {
        let id = app.bundleIdentifier?.lowercased() ?? ""
        return webAppIdentifierMarkers.contains(where: id.contains) || app.path.contains("/Chrome Apps.localized/")
    }

    private static func normalizedKey(_ name: String) -> String {
        var key = name.lowercased()
        for suffix in strippedSuffixes where key.hasSuffix(suffix) {
            key.removeLast(suffix.count)
        }
        return key
    }

    private static func identifierCandidates(for key: String, groupContainer: Bool) -> [String] {
        if groupContainer {
            var candidates: [String] = []
            if key.hasPrefix("group.") { candidates.append(String(key.dropFirst(6))) }
            if let dot = key.firstIndex(of: "."), key.distance(from: key.startIndex, to: dot) == 10 {
                candidates.append(String(key[key.index(after: dot)...]))
            }
            return candidates
        }
        let parts = key.split(separator: ".")
        guard parts.count >= 2 else { return [] }
        return (2...parts.count).map { parts.prefix($0).joined(separator: ".") }
    }
}
