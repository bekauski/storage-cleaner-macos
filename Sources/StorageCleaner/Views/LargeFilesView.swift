import StorageCore
import SwiftUI

private struct LargeFileRow: Identifiable {
    let node: FileNode
    let name: String
    let location: String
    let size: Int64
    let modified: Date?
    let advice: SpaceAdvice?

    var id: ObjectIdentifier { ObjectIdentifier(node) }
    var modifiedSortKey: Double { modified?.timeIntervalSince1970 ?? 0 }
    var adviceSortKey: Int { advice?.verdict.rawValue ?? SpaceAdvice.Verdict.allCases.count }

    init(_ node: FileNode) {
        self.node = node
        name = node.name
        location = PathUtilities.abbreviated(node.parent?.path ?? "")
        size = node.size
        modified = node.modificationDate
        advice = SpaceAdvisor.advice(forPath: node.path)
    }
}

struct LargeFilesView: View {
    @Environment(AppModel.self) private var model
    @State private var minimumSize: Int64 = 100_000_000
    @State private var verdictFilter: SpaceAdvice.Verdict?
    @State private var searchText = ""
    @State private var selection = Set<ObjectIdentifier>()
    @State private var sortOrder = [KeyPathComparator(\LargeFileRow.size, order: .reverse)]
    @State private var trashCandidates: [FileNode] = []
    @State private var reportMessage: String?

    private static let thresholds: [Int64] = [50_000_000, 100_000_000, 500_000_000, 1_000_000_000]

    var body: some View {
        if model.scan.root == nil {
            if model.scan.isScanning {
                ProgressView("Scanning…")
            } else {
                ContentUnavailableView {
                    Label("No scan yet", systemImage: "doc.text.magnifyingglass")
                } description: {
                    Text("Scan to list the largest files on your disk.")
                } actions: {
                    Button("Scan \(model.scope.title)") { model.analyze() }
                }
            }
        } else {
            list
        }
    }

    private var list: some View {
        let _ = model.scan.revision
        let rows = filteredRows.sorted(using: sortOrder)
        let safeSize = rows.filter { $0.advice?.verdict == .safe }.reduce(0) { $0 + $1.size }
        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                Picker("Minimum size", selection: $minimumSize) {
                    ForEach(Self.thresholds, id: \.self) { Text($0.formattedBytes).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .help("Minimum file size")
                Picker("Show", selection: $verdictFilter) {
                    Text("All files").tag(SpaceAdvice.Verdict?.none)
                    Divider()
                    ForEach(SpaceAdvice.Verdict.allCases, id: \.self) { verdict in
                        Text(verdict.title).tag(Optional(verdict))
                    }
                }
                .labelsHidden()
                .fixedSize()
                .help("Show only files with this advice")
                Spacer()
                summary(rows: rows, safeSize: safeSize)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            Divider()
            table(rows)
            Divider()
            AdviceBar(rows: rows.filter { selection.contains($0.id) })
        }
        .searchable(text: $searchText, placement: .toolbar, prompt: "Filter by name or folder")
        .confirmationDialog(
            trashTitle,
            isPresented: Binding(get: { !trashCandidates.isEmpty }, set: { if !$0 { trashCandidates = [] } })
        ) {
            Button("Move to Trash", role: .destructive) { trash(trashCandidates) }
        } message: {
            Text(trashMessage)
        }
        .alert(
            "Some files were not moved",
            isPresented: Binding(get: { reportMessage != nil }, set: { if !$0 { reportMessage = nil } })
        ) {
            Button("OK") {}
        } message: {
            Text(reportMessage ?? "")
        }
    }

    private func summary(rows: [LargeFileRow], safeSize: Int64) -> some View {
        HStack(spacing: 0) {
            Text("\(rows.count) files · \(rows.reduce(0) { $0 + $1.size }.formattedBytes)")
                .foregroundStyle(.secondary)
            if safeSize > 0 {
                Text(" · ").foregroundStyle(.secondary)
                Text("\(safeSize.formattedBytes) safe to delete").foregroundStyle(.green)
            }
        }
        .monospacedDigit()
        .lineLimit(1)
    }

    private func table(_ rows: [LargeFileRow]) -> some View {
        Table(rows, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("Name", value: \.name) { row in
                HStack(spacing: 6) {
                    Image(systemName: FileIcon.symbol(forFileNamed: row.name))
                        .foregroundStyle(.secondary)
                        .frame(width: 18)
                    Text(row.name).lineLimit(1).truncationMode(.middle)
                }
                .help(PathUtilities.canonical(row.node.path))
            }
            .width(min: 160)
            TableColumn("Advice", value: \.adviceSortKey) { row in
                if let advice = row.advice {
                    VerdictBadge(advice: advice)
                } else {
                    Text("—").foregroundStyle(.tertiary)
                }
            }
            .width(min: 96, ideal: 104, max: 120)
            TableColumn("Location", value: \.location) { row in
                Text(row.location)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(.secondary)
                    .help(row.location)
            }
            .width(min: 120)
            TableColumn("Size", value: \.size) { row in
                Text(row.size.formattedBytes).monospacedDigit()
            }
            .width(min: 70, ideal: 90, max: 110)
            TableColumn("Modified", value: \.modifiedSortKey) { row in
                Text(row.modified?.formatted(date: .abbreviated, time: .omitted) ?? "—")
                    .foregroundStyle(.secondary)
            }
            .width(min: 90, ideal: 110, max: 130)
        }
        .contextMenu(forSelectionType: ObjectIdentifier.self) { ids in
            let nodes = rows.filter { ids.contains($0.id) }.map(\.node)
            if let first = nodes.first {
                Button("Show in Finder") { FinderActions.reveal(first.path) }
                Button("Show in Space Explorer") { model.show(first) }
                Button("Copy Path") { FinderActions.copyPath(nodes.map(\.path).joined(separator: "\n")) }
                Divider()
                Button("Move to Trash…", role: .destructive) { trashCandidates = nodes }
            }
        } primaryAction: { ids in
            if let node = rows.first(where: { ids.contains($0.id) })?.node { FinderActions.reveal(node.path) }
        }
        .onDeleteCommand { trashCandidates = rows.filter { selection.contains($0.id) }.map(\.node) }
    }

    private var filteredRows: [LargeFileRow] {
        model.scan.largeFiles
            .filter { $0.size >= minimumSize }
            .map(LargeFileRow.init)
            .filter { row in
                (verdictFilter == nil || row.advice?.verdict == verdictFilter)
                    && (searchText.isEmpty
                        || row.name.localizedCaseInsensitiveContains(searchText)
                        || row.location.localizedCaseInsensitiveContains(searchText))
            }
    }

    private var trashTitle: String {
        trashCandidates.count == 1
            ? "Move “\(trashCandidates[0].name)” to the Trash?"
            : "Move \(trashCandidates.count) files to the Trash?"
    }

    private var trashMessage: String {
        let size = "\(trashCandidates.reduce(0) { $0 + $1.size }.formattedBytes) will be moved to the Trash."
        guard let warning = SpaceAdvisor.removalWarning(forPaths: trashCandidates.map(\.path)) else { return size }
        return "\(warning)\n\n\(size)"
    }

    private func trash(_ nodes: [FileNode]) {
        let targets = nodes.map { RemovalTarget(path: $0.path, size: $0.size) }
        Task {
            let report = await FileRemover.remove(targets, mode: .moveToTrash)
            model.didRemove(report.removedPaths)
            selection = []
            if !report.failures.isEmpty { reportMessage = report.summary(movedToTrash: true) }
        }
    }
}

private struct AdviceBar: View {
    let rows: [LargeFileRow]

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            content
            Spacer(minLength: 0)
        }
        .font(.callout)
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(minHeight: 34)
    }

    @ViewBuilder
    private var content: some View {
        if rows.count == 1, let row = rows.first {
            if let advice = row.advice {
                VerdictBadge(advice: advice)
                Text(advice.text)
            } else {
                Text("No advice for this file. Find out what it is before deleting it.")
                    .foregroundStyle(.secondary)
            }
        } else if rows.count > 1 {
            let total = rows.reduce(0) { $0 + $1.size }
            let safe = rows.filter { $0.advice?.verdict == .safe }.reduce(0) { $0 + $1.size }
            Text("\(rows.count) files selected · \(total.formattedBytes) · \(safe.formattedBytes) of it safe to delete")
                .monospacedDigit()
                .foregroundStyle(.secondary)
        } else {
            Text("Select a file to see what it is and whether you can delete it.")
                .foregroundStyle(.secondary)
        }
    }
}
