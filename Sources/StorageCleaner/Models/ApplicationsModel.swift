import AppKit
import StorageCore

@MainActor @Observable
final class ApplicationsModel {
    private(set) var installed: [InstalledApp] = []
    private(set) var footprints: [AppFootprint] = []
    private(set) var isLoading = false
    private(set) var hasResults = false
    var selection: AppFootprint.ID?

    nonisolated static let unusedInterval: TimeInterval = 180 * 86_400

    func discover() async -> [InstalledApp] {
        isLoading = true
        installed = await ApplicationInventory.discover()
        return installed
    }

    func measure() async {
        defer { isLoading = false }
        footprints = await ApplicationInventory.footprints(of: installed)
        hasResults = true
    }

    var unusedApps: [AppFootprint] {
        footprints.filter { $0.isUnused }
    }

    func footprint(withID id: AppFootprint.ID?) -> AppFootprint? {
        footprints.first { $0.id == id }
    }

    func isRunning(_ app: InstalledApp) -> Bool {
        guard let identifier = app.bundleIdentifier else { return false }
        return !NSRunningApplication.runningApplications(withBundleIdentifier: identifier).isEmpty
    }

    func uninstall(_ footprint: AppFootprint, including locations: [AppDataLocation]) async -> RemovalReport {
        let app = footprint.app
        if let refusal = SafetyGuard.refusalReason(for: app.path) {
            return RemovalReport(failures: [RemovalFailure(path: app.path, reason: refusal)])
        }
        do {
            _ = try await NSWorkspace.shared.recycle([app.url])
        } catch {
            return RemovalReport(failures: [RemovalFailure(path: app.path, reason: error.localizedDescription)])
        }

        var report = await FileRemover.remove(
            locations.map { RemovalTarget(path: $0.path, size: $0.size) }, mode: .moveToTrash)
        report.removedPaths.append(app.path)
        report.removedBytes += footprint.bundleSize
        return report
    }

    func forget(_ removedPaths: [String]) {
        let isRemoved = { (path: String) in removedPaths.contains { PathUtilities.isPath(path, inside: $0) } }
        footprints =
            footprints
            .filter { !isRemoved($0.app.path) }
            .map { $0.removingLocations(where: isRemoved) }
        if footprint(withID: selection) == nil { selection = nil }
    }
}
