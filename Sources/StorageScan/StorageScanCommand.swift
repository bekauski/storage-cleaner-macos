import Foundation
import StorageCore

@main
struct StorageScanCommand {
    static func main() async {
        var arguments = Array(CommandLine.arguments.dropFirst())
        if arguments.contains("--help") || arguments.contains("-h") {
            print(
                """
                Usage: storage-scan [path] [--top N] [--cleanup] [--apps]
                  path       Folder to analyse (default: the whole data volume)
                  --top N    Number of hotspots to list (default 15)
                  --cleanup  Dry run of the Smart Cleanup rules
                  --apps     Applications ranked by total footprint
                """)
            return
        }
        let showCleanup = take("--cleanup", from: &arguments)
        let showApps = take("--apps", from: &arguments)
        var top = 15
        if let index = arguments.firstIndex(of: "--top"), index + 1 < arguments.count {
            top = Int(arguments[index + 1]) ?? top
            arguments.removeSubrange(index...index + 1)
        }
        let path = arguments.first ?? PathUtilities.dataVolumePath

        await scan(path, top: top)
        if showCleanup || showApps {
            let apps = await ApplicationInventory.discover()
            if showCleanup { await cleanupReport(apps: apps) }
            if showApps { await appsReport(apps: apps) }
        }
    }

    private static func scan(_ path: String, top: Int) async {
        print("Scanning \(path)…")
        do {
            let result = try await DiskScanner.scan(path: path)
            let seconds =
                Double(result.duration.components.seconds) + Double(result.duration.components.attoseconds) / 1e18
            print(
                """
                \(result.root.size.formattedBytes) in \(result.fileCount.formatted()) files and \
                \(result.directoryCount.formatted()) folders · \(String(format: "%.1f", seconds)) s · \
                \(result.inaccessibleCount) folders not readable\(FullDiskAccess.isGranted ? "" : " (Full Disk Access is off)")
                """)
            heading("Biggest space users")
            let minimum = max(256_000_000, result.root.size / 200)
            for node in result.root.hotspots(minimumSize: minimum, limit: top) {
                row(node.size, PathUtilities.abbreviated(node.path))
                if let advice = SpaceAdvisor.advice(forPath: node.path) {
                    print(String(repeating: " ", count: 12) + "↳ [\(advice.verdict.title)] " + advice.text)
                }
            }
        } catch {
            print("Scan failed: \(error)")
        }
    }

    private static func cleanupReport(apps: [InstalledApp]) async {
        let context = CleanupContext(installedIdentifiers: ApplicationInventory.identifierIndex(for: apps))
        let groups = await CleanupAnalyzer().analyze(context: context)
        heading("Smart Cleanup (dry run — nothing is deleted)")
        var recommendedTotal: Int64 = 0
        for group in groups {
            let recommended = group.items.filter(\.isRecommended).reduce(0) { $0 + $1.size }
            recommendedTotal += recommended
            let safety = group.rule.safety == .safe ? "safe" : "review"
            row(
                group.totalSize,
                "\(group.rule.title) [\(safety)] · \(group.items.count) items, \(recommended.formattedBytes) selected")
            for item in group.items.prefix(3) {
                print(String(repeating: " ", count: 14) + "\(item.size.formattedBytes)  \(item.title)")
            }
        }
        print("\nSelected by default: \(recommendedTotal.formattedBytes)")
    }

    private static func appsReport(apps: [InstalledApp]) async {
        let footprints = await ApplicationInventory.footprints(of: apps).sorted { $0.totalSize > $1.totalSize }
        heading("Applications by total footprint (app + its data)")
        for footprint in footprints.prefix(20) {
            let used = footprint.lastUsed?.formatted(date: .abbreviated, time: .omitted) ?? "unknown"
            row(
                footprint.totalSize,
                "\(footprint.app.name) — app \(footprint.bundleSize.formattedBytes), data \(footprint.dataSize.formattedBytes), last used \(used)"
            )
        }
    }

    private static func take(_ flag: String, from arguments: inout [String]) -> Bool {
        guard let index = arguments.firstIndex(of: flag) else { return false }
        arguments.remove(at: index)
        return true
    }

    private static func heading(_ title: String) { print("\n\(title)\n" + String(repeating: "─", count: title.count)) }

    private static func row(_ size: Int64, _ text: String) {
        print(size.formattedBytes.padding(toLength: 11, withPad: " ", startingAt: 0) + " " + text)
    }
}
