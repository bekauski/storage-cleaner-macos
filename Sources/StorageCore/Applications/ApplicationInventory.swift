import CoreServices
import Foundation

public enum ApplicationInventory {
    public static func discover() async -> [InstalledApp] {
        async let spotlightPaths = spotlightApplicationPaths()
        let scannedPaths = await Parallel.run { standardLocationPaths() }
        var unique = Set(scannedPaths)
        for path in await spotlightPaths where isEligibleSpotlightResult(path) {
            unique.insert(path)
        }
        let apps = await Parallel.map(Array(unique)) { readApp(atPath: $0) }
        return apps.compactMap { $0 }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    public static func footprints(of apps: [InstalledApp], home: String = PathUtilities.homeDirectory) async
        -> [AppFootprint]
    {
        let removable = apps.filter(\.isUserRemovable)
        let matcher = await Parallel.run { AppDataMatcher(home: home) }
        let locations = matcher.locations(for: removable)

        let allPaths = removable.map(\.path) + locations.flatMap { $0.map(\.path) }
        let sizes = await DiskUsage.allocatedSizes(ofPaths: allPaths)
        let lastUsed = await Parallel.map(removable) { lastUsedDate(ofAppAt: $0.path) }

        var cursor = removable.count
        return removable.enumerated().map { index, app in
            let measured = locations[index].map { location -> AppDataLocation in
                defer { cursor += 1 }
                return AppDataLocation(path: location.path, label: location.label, size: sizes[cursor])
            }
            return AppFootprint(
                app: app,
                bundleSize: sizes[index],
                dataLocations: measured.filter { $0.size > 0 }.sorted { $0.size > $1.size },
                lastUsed: lastUsed[index]
            )
        }
    }

    public static func identifierIndex(for apps: [InstalledApp]) -> BundleIdentifierIndex {
        BundleIdentifierIndex(
            identifiers: apps.flatMap { [$0.bundleIdentifier].compactMap { $0 } + $0.embeddedIdentifiers })
    }

    private static func standardLocationPaths() -> [String] {
        let roots: [(String, Int)] = [
            ("/Applications", 3),
            (PathUtilities.join(PathUtilities.homeDirectory, "Applications"), 3),
            ("/System/Applications", 2),
            ("/System/Library/CoreServices", 1),
        ]
        var found: [String] = []
        for (root, maxDepth) in roots {
            var pending = [(root, 0)]
            while let (directory, depth) = pending.popLast() {
                for entry in DiskUsage.entries(atPath: directory) where entry.kind == .directory {
                    let path = PathUtilities.join(directory, entry.name)
                    if entry.name.hasSuffix(".app") {
                        found.append(path)
                    } else if depth + 1 < maxDepth, !entry.isHidden {
                        pending.append((path, depth + 1))
                    }
                }
            }
        }
        return found
    }

    private static func spotlightApplicationPaths() async -> [String] {
        let query = "kMDItemContentType == 'com.apple.application-bundle'"
        guard let output = try? await Shell.run("/usr/bin/mdfind", ["-0", query]), output.status == 0 else { return [] }
        return output.stdout.split(separator: "\0").map(String.init)
    }

    private static func isEligibleSpotlightResult(_ path: String) -> Bool {
        let excluded = ["/.Trash/", "/System/Volumes/", "/private/", "/Library/Developer/CoreSimulator/"]
        return path.hasSuffix(".app")
            && !path.dropLast(4).contains(".app/")
            && !excluded.contains { path.contains($0) }
    }

    static func readApp(atPath path: String) -> InstalledApp? {
        guard let info = BundleInfo.read(bundleAt: path) else { return nil }
        let fileName = String(PathUtilities.lastComponent(of: path).dropLast(4))
        let aliases = Set(
            [fileName, info["CFBundleName"] as? String, info["CFBundleDisplayName"] as? String]
                .compactMap { $0?.lowercased() }
                .filter { $0.count >= 3 })
        return InstalledApp(
            path: path,
            name: fileName,
            bundleIdentifier: info["CFBundleIdentifier"] as? String,
            version: info["CFBundleShortVersionString"] as? String,
            aliases: Array(aliases),
            embeddedIdentifiers: BundleInfo.embeddedIdentifiers(inAppAt: path),
            isUserRemovable: isUserRemovable(path)
        )
    }

    private static func isUserRemovable(_ path: String) -> Bool {
        let userRoots = ["/Applications/", PathUtilities.join(PathUtilities.homeDirectory, "Applications/")]
        guard userRoots.contains(where: path.hasPrefix) else { return false }
        var info = statfs()
        guard statfs(path, &info) == 0 else { return false }
        let mountPoint = withUnsafeBytes(of: info.f_mntonname) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
        return mountPoint == PathUtilities.dataVolumePath
    }

    static func lastUsedDate(ofAppAt path: String) -> Date? {
        guard let item = MDItemCreateWithURL(kCFAllocatorDefault, URL(fileURLWithPath: path) as CFURL) else {
            return nil
        }
        return MDItemCopyAttribute(item, "kMDItemLastUsedDate" as CFString) as? Date
    }
}
