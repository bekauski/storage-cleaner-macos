import StorageCore
import SwiftUI

struct ExplorerRow: Identifiable {
    enum ID: Hashable {
        case node(ObjectIdentifier)
        case looseFiles
    }

    let id: ID
    let node: FileNode?
    let name: String
    let size: Int64
    let fraction: Double
    let fileCount: Int
    let modified: Date?
    let symbol: String
    let tint: Color

    var modifiedSortKey: Double { modified?.timeIntervalSince1970 ?? 0 }
    var canOpen: Bool { node?.isDirectory == true && node?.children.isEmpty == false }
    var canTrash: Bool { node?.kind == .file || node?.kind == .directory }

    static func rows(for folder: FileNode) -> [ExplorerRow] {
        let total = Double(max(folder.size, 1))
        var rows = folder.children.map { node in
            ExplorerRow(
                id: .node(ObjectIdentifier(node)), node: node, name: node.name, size: node.size,
                fraction: Double(node.size) / total, fileCount: node.fileCount, modified: node.modificationDate,
                symbol: FileIcon.symbol(for: node), tint: FileIcon.tint(for: node)
            )
        }
        if folder.looseFileCount > 0 {
            rows.append(
                ExplorerRow(
                    id: .looseFiles, node: nil,
                    name: folder.looseFileCount == 1
                        ? "1 smaller file" : "\(folder.looseFileCount.formatted()) smaller files",
                    size: folder.looseFileSize, fraction: Double(folder.looseFileSize) / total,
                    fileCount: folder.looseFileCount, modified: nil, symbol: "doc.on.doc", tint: .secondary
                ))
        }
        return rows
    }
}

struct ExplorerView: View {
    @Environment(AppModel.self) private var model
    @State private var selection = Set<ExplorerRow.ID>()
    @State private var sortOrder = [KeyPathComparator(\ExplorerRow.size, order: .reverse)]
    @State private var trashCandidates: [FileNode] = []
    @State private var reportMessage: String?

    var body: some View {
        if let folder = model.scan.currentFolder {
            browser(folder)
        } else if model.scan.isScanning {
            ProgressView("Scanning…")
        } else {
            ContentUnavailableView {
                Label("No scan yet", systemImage: "folder")
            } description: {
                Text("Scan to browse folders sorted by the space they use.")
            } actions: {
                Button("Scan \(model.scope.title)") { model.analyze() }
            }
        }
    }

    private func browser(_ folder: FileNode) -> some View {
        let _ = model.scan.revision
        let rows = ExplorerRow.rows(for: folder).sorted(using: sortOrder)
        return VStack(spacing: 0) {
            BreadcrumbBar(folder: folder)
            Divider()
            Table(rows, selection: $selection, sortOrder: $sortOrder) {
                TableColumn("Name", value: \.name) { row in
                    NameCell(row: row)
                }
                .width(min: 200)
                TableColumn("Size", value: \.size) { row in
                    SizeCell(size: row.size, fraction: row.fraction)
                }
                .width(min: 110, ideal: 130, max: 200)
                TableColumn("Share", value: \.fraction) { row in
                    Text(row.fraction.formatted(.percent.precision(.fractionLength(row.fraction < 0.095 ? 1 : 0))))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .width(56)
                TableColumn("Files", value: \.fileCount) { row in
                    Text(row.node?.kind == .unaccounted ? "—" : row.fileCount.formatted())
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .width(min: 60, ideal: 70, max: 100)
                TableColumn("Modified", value: \.modifiedSortKey) { row in
                    Text(row.modified?.formatted(date: .abbreviated, time: .omitted) ?? "—")
                        .foregroundStyle(.secondary)
                }
                .width(min: 90, ideal: 110, max: 130)
            }
            .contextMenu(forSelectionType: ExplorerRow.ID.self) { ids in
                contextMenu(for: nodes(for: ids, in: rows))
            } primaryAction: { ids in
                guard let node = nodes(for: ids, in: rows).first else { return }
                if !node.isDirectory {
                    FinderActions.reveal(node.path)
                } else if !node.children.isEmpty {
                    model.scan.open(node)
                }
            }
            .onDeleteCommand { requestTrash(nodes(for: selection, in: rows)) }
        }
        .onChange(of: ObjectIdentifier(folder), initial: true) {
            if let pending = model.scan.pendingSelection {
                selection = [.node(ObjectIdentifier(pending))]
                model.scan.pendingSelection = nil
            } else {
                selection = []
            }
        }
        .confirmationDialog(trashTitle, isPresented: trashBinding) {
            Button("Move to Trash", role: .destructive) { trash(trashCandidates) }
        } message: {
            Text(trashMessage)
        }
        .alert("Some items were not moved", isPresented: reportBinding) {
            Button("OK") {}
        } message: {
            Text(reportMessage ?? "")
        }
    }

    @ViewBuilder
    private func contextMenu(for nodes: [FileNode]) -> some View {
        if nodes.count == 1, let node = nodes.first, node.isDirectory, !node.children.isEmpty {
            Button("Open") { model.scan.open(node) }
        }
        if !nodes.isEmpty {
            Button("Show in Finder") { FinderActions.reveal(nodes[0].path) }
            Button("Copy Path") { FinderActions.copyPath(nodes.map(\.path).joined(separator: "\n")) }
            Divider()
            Button("Move to Trash…", role: .destructive) { requestTrash(nodes) }
        }
    }

    private func nodes(for ids: Set<ExplorerRow.ID>, in rows: [ExplorerRow]) -> [FileNode] {
        rows.filter { ids.contains($0.id) && $0.canTrash }.compactMap(\.node)
    }

    private func requestTrash(_ nodes: [FileNode]) {
        trashCandidates = nodes.filter { $0.kind != .unaccounted && !$0.isRoot }
    }

    private func trash(_ nodes: [FileNode]) {
        let targets = nodes.map { RemovalTarget(path: $0.path, size: $0.size) }
        Task {
            let report = await FileRemover.remove(targets, mode: .moveToTrash)
            model.didRemove(report.removedPaths)
            if !report.failures.isEmpty { reportMessage = report.summary(movedToTrash: true) }
        }
    }

    private var trashTitle: String {
        trashCandidates.count == 1
            ? "Move “\(trashCandidates[0].name)” to the Trash?"
            : "Move \(trashCandidates.count) items to the Trash?"
    }

    private var trashMessage: String {
        let size =
            "\(trashCandidates.reduce(0) { $0 + $1.size }.formattedBytes) will be moved to the Trash. You can restore it from there."
        guard let warning = SpaceAdvisor.removalWarning(forPaths: trashCandidates.map(\.path)) else { return size }
        return "\(warning)\n\n\(size)"
    }

    private var trashBinding: Binding<Bool> {
        Binding(get: { !trashCandidates.isEmpty }, set: { if !$0 { trashCandidates = [] } })
    }

    private var reportBinding: Binding<Bool> {
        Binding(get: { reportMessage != nil }, set: { if !$0 { reportMessage = nil } })
    }
}

private struct NameCell: View {
    let row: ExplorerRow

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: row.symbol)
                .foregroundStyle(row.tint)
                .frame(width: 18)
            Text(row.name)
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(row.node == nil ? .secondary : .primary)
            if let node = row.node {
                if node.kind == .unaccounted {
                    Image(systemName: "info.circle")
                        .foregroundStyle(.secondary)
                        .help(
                            "Used space the scan could not see: local snapshots, purgeable space and folders macOS protects. Granting Full Disk Access reduces it."
                        )
                } else if !node.isReadable {
                    Text("not readable")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .help("This folder could not be read. Grant Full Disk Access to include it.")
                }
            }
        }
        .help(tooltip)
    }

    private var tooltip: String {
        guard let node = row.node, node.kind != .unaccounted else { return "" }
        let path = PathUtilities.canonical(node.path)
        guard let advice = SpaceAdvisor.advice(forPath: node.path), advice.isSpecific else { return path }
        return "\(path)\n\n\(advice.verdict.title): \(advice.text)"
    }
}

private struct BreadcrumbBar: View {
    @Environment(AppModel.self) private var model
    let folder: FileNode

    var body: some View {
        HStack(spacing: 8) {
            Button {
                model.scan.goUp()
            } label: {
                Image(systemName: "chevron.up")
            }
            .disabled(folder.isRoot)
            .help("Enclosing folder")
            .keyboardShortcut(.upArrow, modifiers: .command)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(folder.ancestors + [folder]) { node in
                        if !node.isRoot {
                            Image(systemName: "chevron.compact.right").foregroundStyle(.tertiary)
                        }
                        Button(title(for: node)) { model.scan.open(node) }
                            .buttonStyle(.plain)
                            .foregroundStyle(node === folder ? .primary : .secondary)
                            .fontWeight(node === folder ? .semibold : .regular)
                    }
                }
            }
            .defaultScrollAnchor(.trailing)

            Text("\(folder.size.formattedBytes) · \(folder.fileCount.formatted()) files")
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .fixedSize()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func title(for node: FileNode) -> String {
        node.isRoot ? (model.scan.scope?.title ?? PathUtilities.abbreviated(node.path)) : node.name
    }
}
