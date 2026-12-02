import Foundation
import StorageCore

@MainActor @Observable
final class ScanModel {
    enum Phase: Equatable {
        case idle
        case scanning
        case finished
        case failed(String)
    }

    private(set) var phase: Phase = .idle
    private(set) var progress: ScanProgress.Snapshot?
    private(set) var result: ScanResult?
    private(set) var scope: ScanScope?
    private(set) var hotspots: [FileNode] = []
    private(set) var largeFiles: [FileNode] = []
    private(set) var revision = 0

    var currentFolder: FileNode?
    var pendingSelection: FileNode?

    private var activeProgress: ScanProgress?

    var isScanning: Bool { phase == .scanning }
    var root: FileNode? { result?.root }

    static let unaccountedName = "Hidden & protected data"
    static let largeFileThreshold: Int64 = 50_000_000

    func start(scope: ScanScope, measureVolumeUsage: @escaping @MainActor () async -> Int64?) {
        guard !isScanning else { return }
        let progress = ScanProgress()
        activeProgress = progress
        self.progress = nil
        phase = .scanning

        Task {
            let poller = Task {
                while !Task.isCancelled {
                    self.progress = progress.snapshot()
                    try? await Task.sleep(for: .milliseconds(120))
                }
            }
            defer { poller.cancel() }

            do {
                let result = try await DiskScanner.scan(path: scope.path, progress: progress)
                if result.wasCancelled {
                    phase = self.result == nil ? .idle : .finished
                    return
                }
                if scope == .startupDisk, let used = await measureVolumeUsage() {
                    result.root.addUnaccountedSpace(used - result.root.size, name: Self.unaccountedName)
                }
                self.result = result
                self.scope = scope
                currentFolder = result.root
                refreshDerivedData()
                phase = .finished
            } catch {
                phase = .failed(String(describing: error))
            }
        }
    }

    func cancel() { activeProgress?.cancel() }

    func open(_ folder: FileNode) {
        guard folder.isDirectory else { return }
        currentFolder = folder
    }

    func goUp() {
        if let parent = currentFolder?.parent { currentFolder = parent }
    }

    func reveal(_ node: FileNode) {
        if node.isDirectory {
            currentFolder = node
            pendingSelection = nil
        } else {
            currentFolder = node.parent ?? node
            pendingSelection = node
        }
    }

    func removeNodes(atPaths paths: [String]) {
        guard let root else { return }
        var changed = false
        for path in paths {
            guard let node = root.descendant(atPath: path), let parent = node.parent else { continue }
            if let current = currentFolder, current === node || current.ancestors.contains(where: { $0 === node }) {
                currentFolder = parent
            }
            parent.remove(node)
            changed = true
        }
        if changed { refreshDerivedData() }
    }

    private func refreshDerivedData() {
        guard let root else { return }
        let scanned = root.size - (root.children.first { $0.kind == .unaccounted }?.size ?? 0)
        hotspots = root.hotspots(minimumSize: max(250_000_000, scanned / 200), limit: 12)
        largeFiles = root.largeFiles(minimumSize: Self.largeFileThreshold)
        revision += 1
    }
}
