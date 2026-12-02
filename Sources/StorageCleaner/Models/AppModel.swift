import AppKit
import StorageCore

@MainActor @Observable
final class AppModel {
    var section: AppSection = .overview
    var scope: ScanScope = .startupDisk

    let scan = ScanModel()
    let cleanup = CleanupModel()
    let apps = ApplicationsModel()

    private(set) var volume: VolumeUsage?
    private(set) var hasFullDiskAccess = FullDiskAccess.isGranted
    private(set) var snapshots: [String] = []
    private(set) var hasAnalyzed = false

    var isBusy: Bool { scan.isScanning || cleanup.isAnalyzing || apps.isLoading }

    init() {
        Task { await refreshSystemInfo() }
    }

    func analyze() {
        guard !isBusy else { return }
        hasAnalyzed = true
        scan.start(scope: scope) { [weak self] in
            guard let self else { return nil }
            await refreshSystemInfo()
            return volume?.dataVolumeUsed
        }
        Task {
            let installed = await apps.discover()
            async let measured: Void = apps.measure()
            async let analyzed: Void = cleanup.analyze(installedApps: installed)
            _ = await (measured, analyzed)
        }
    }

    func stop() {
        scan.cancel()
    }

    func refreshSystemInfo() async {
        hasFullDiskAccess = FullDiskAccess.isGranted
        async let usage = VolumeUsage.startupDisk()
        async let snapshotList = LocalSnapshots.list()
        volume = await usage
        snapshots = await snapshotList
    }

    func didRemove(_ paths: [String]) {
        guard !paths.isEmpty else { return }
        let removed = paths.map(PathUtilities.canonical)
        scan.removeNodes(atPaths: removed)
        cleanup.forget(removed)
        apps.forget(removed)
        Task { await refreshSystemInfo() }
    }

    func deleteSnapshots() async {
        if await LocalSnapshots.deleteAll() { await refreshSystemInfo() }
    }

    func chooseFolderToScan() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Scan"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        scope = .folder(url)
        analyze()
    }

    func show(_ node: FileNode) {
        scan.reveal(node)
        section = .explorer
    }
}
