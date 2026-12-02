import Foundation
import StorageCore

@MainActor @Observable
final class CleanupModel {
    private(set) var groups: [CleanupGroup] = []
    private(set) var isAnalyzing = false
    private(set) var isCleaning = false
    private(set) var hasResults = false
    private(set) var selection: Set<String> = []

    func analyze(installedApps: [InstalledApp]) async {
        isAnalyzing = true
        defer { isAnalyzing = false }
        let context = CleanupContext(installedIdentifiers: ApplicationInventory.identifierIndex(for: installedApps))
        groups = await CleanupAnalyzer().analyze(context: context)
        hasResults = true
        selectRecommended()
    }

    var categories: [CleanupCategory] {
        CleanupCategory.allCases.filter { category in groups.contains { $0.rule.category == category } }
    }

    func groups(in category: CleanupCategory) -> [CleanupGroup] {
        groups.filter { $0.rule.category == category }
    }

    var selectedItems: [CleanupItem] {
        groups.flatMap { $0.items.filter { selection.contains($0.path) } }
    }

    var selectedSize: Int64 { selectedItems.reduce(0) { $0 + $1.size } }

    var recommendedSize: Int64 {
        groups.flatMap(\.items).filter(\.isRecommended).reduce(0) { $0 + $1.size }
    }

    func recommendedSize(in category: CleanupCategory) -> Int64 {
        groups(in: category).flatMap(\.items).filter(\.isRecommended).reduce(0) { $0 + $1.size }
    }

    var selectionIncludesPermanentItems: Bool {
        groups.contains { $0.rule.deletesPermanently && $0.items.contains { selection.contains($0.path) } }
    }

    func isSelected(_ item: CleanupItem) -> Bool { selection.contains(item.path) }

    func setSelected(_ selected: Bool, for item: CleanupItem) {
        if selected { selection.insert(item.path) } else { selection.remove(item.path) }
    }

    func selectRecommended() {
        selection = Set(groups.flatMap(\.items).filter(\.isRecommended).map(\.path))
    }

    func deselectAll() { selection.removeAll() }

    func cleanSelection(mode: RemovalMode) async -> RemovalReport {
        isCleaning = true
        defer { isCleaning = false }
        var permanent: [RemovalTarget] = []
        var regular: [RemovalTarget] = []
        for group in groups {
            for item in group.items where selection.contains(item.path) {
                let target = RemovalTarget(path: item.path, size: item.size)
                if group.rule.deletesPermanently { permanent.append(target) } else { regular.append(target) }
            }
        }
        async let permanentReport = FileRemover.remove(permanent, mode: .deletePermanently)
        async let regularReport = FileRemover.remove(regular, mode: mode)
        let reports = await [permanentReport, regularReport]
        return RemovalReport(
            removedPaths: reports.flatMap(\.removedPaths),
            removedBytes: reports.reduce(0) { $0 + $1.removedBytes },
            failures: reports.flatMap(\.failures)
        )
    }

    func forget(_ removedPaths: [String]) {
        for index in groups.indices {
            groups[index].removeItems { item in
                removedPaths.contains { PathUtilities.isPath(item.path, inside: $0) }
            }
        }
        groups.removeAll { $0.items.isEmpty }
        selection.formIntersection(groups.flatMap(\.items).map(\.path))
    }
}
