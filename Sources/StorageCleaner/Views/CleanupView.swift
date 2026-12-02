import StorageCore
import SwiftUI

struct CleanupView: View {
    @Environment(AppModel.self) private var model
    @State private var expandedGroups = Set<String>()
    @State private var isConfirming = false
    @State private var reportMessage: String?

    var body: some View {
        let cleanup = model.cleanup
        if cleanup.isAnalyzing && !cleanup.hasResults {
            ProgressView("Looking for reclaimable space…")
        } else if !cleanup.hasResults {
            ContentUnavailableView {
                Label("Not analyzed yet", systemImage: "sparkles")
            } description: {
                Text("Scan to find caches, build artifacts and leftovers of removed apps.")
            } actions: {
                Button("Scan Now") { model.analyze() }
            }
        } else if cleanup.groups.isEmpty {
            ContentUnavailableView(
                "Nothing to clean up", systemImage: "checkmark.circle",
                description: Text("No reclaimable data was found."))
        } else {
            groupList
        }
    }

    private var groupList: some View {
        let cleanup = model.cleanup
        return List {
            ForEach(cleanup.categories) { category in
                Section {
                    ForEach(cleanup.groups(in: category)) { group in
                        CleanupGroupRow(group: group, isExpanded: expansionBinding(for: group.id))
                    }
                } header: {
                    Label(category.title, systemImage: category.systemImage)
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
        .confirmationDialog(
            "Clean up \(cleanup.selectedSize.formattedBytes)?", isPresented: $isConfirming, titleVisibility: .visible
        ) {
            Button("Move to Trash") { clean(mode: .moveToTrash) }
            Button("Delete Permanently", role: .destructive) { clean(mode: .deletePermanently) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(confirmationMessage)
        }
        .alert(
            "Cleanup finished",
            isPresented: Binding(get: { reportMessage != nil }, set: { if !$0 { reportMessage = nil } })
        ) {
            Button("OK") {}
        } message: {
            Text(reportMessage ?? "")
        }
    }

    private var actionBar: some View {
        let cleanup = model.cleanup
        return VStack(spacing: 0) {
            Divider()
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(cleanup.selectedSize.formattedBytes) selected")
                        .font(.headline)
                        .monospacedDigit()
                    Text("\(cleanup.selection.count) items · recommended \(cleanup.recommendedSize.formattedBytes)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Menu("Select") {
                    Button("Recommended Items") { cleanup.selectRecommended() }
                    Button("None") { cleanup.deselectAll() }
                }
                .fixedSize()
                if cleanup.isCleaning {
                    ProgressView().controlSize(.small)
                }
                Button("Clean Up…") { isConfirming = true }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(cleanup.selection.isEmpty || cleanup.isCleaning)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(.bar)
    }

    private var confirmationMessage: String {
        var message =
            "\(model.cleanup.selection.count) items will be removed. Moving them to the Trash lets you restore them; the space is freed when you empty the Trash."
        if model.cleanup.selectionIncludesPermanentItems {
            message += " Items that are already in the Trash are deleted permanently."
        }
        return message
    }

    private func clean(mode: RemovalMode) {
        Task {
            let report = await model.cleanup.cleanSelection(mode: mode)
            model.didRemove(report.removedPaths)
            reportMessage = report.summary(movedToTrash: mode == .moveToTrash)
        }
    }

    private func expansionBinding(for id: String) -> Binding<Bool> {
        Binding(
            get: { expandedGroups.contains(id) },
            set: { isExpanded in
                if isExpanded { expandedGroups.insert(id) } else { expandedGroups.remove(id) }
            }
        )
    }
}

private struct CleanupGroupRow: View {
    @Environment(AppModel.self) private var model
    let group: CleanupGroup
    @Binding var isExpanded: Bool

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            ForEach(group.items) { item in
                CleanupItemRow(item: item)
            }
        } label: {
            HStack(alignment: .center, spacing: 10) {
                Toggle(sources: itemBindings, isOn: \.self) { EmptyView() }
                    .toggleStyle(.checkbox)
                    .labelsHidden()
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(group.rule.title).fontWeight(.medium)
                        SafetyBadge(safety: group.rule.safety)
                    }
                    Text(group.rule.explanation)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 16)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(group.totalSize.formattedBytes).monospacedDigit()
                    Text("\(group.items.count) item\(group.items.count == 1 ? "" : "s")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var itemBindings: [Binding<Bool>] {
        let cleanup = model.cleanup
        return group.items.map { item in
            Binding(get: { cleanup.isSelected(item) }, set: { cleanup.setSelected($0, for: item) })
        }
    }
}

private struct CleanupItemRow: View {
    @Environment(AppModel.self) private var model
    let item: CleanupItem

    var body: some View {
        let cleanup = model.cleanup
        HStack(spacing: 10) {
            Toggle(isOn: Binding(get: { cleanup.isSelected(item) }, set: { cleanup.setSelected($0, for: item) })) {
                EmptyView()
            }
            .toggleStyle(.checkbox)
            .labelsHidden()
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title).lineLimit(1).truncationMode(.middle)
                Text(item.detail ?? PathUtilities.abbreviated(PathUtilities.parent(of: item.path)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 12)
            if let date = item.modificationDate {
                Text(date.relativeDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .help("Last modified \(date.formatted(date: .long, time: .shortened))")
            }
            Text(item.size.formattedBytes)
                .monospacedDigit()
                .frame(minWidth: 72, alignment: .trailing)
            Button {
                FinderActions.reveal(item.path)
            } label: {
                Image(systemName: "magnifyingglass")
            }
            .buttonStyle(.borderless)
            .help("Show in Finder")
        }
        .help(PathUtilities.canonical(item.path))
        .contextMenu {
            Button("Show in Finder") { FinderActions.reveal(item.path) }
            Button("Copy Path") { FinderActions.copyPath(item.path) }
        }
    }
}
