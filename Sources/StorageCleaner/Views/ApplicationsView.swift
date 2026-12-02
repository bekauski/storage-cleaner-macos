import StorageCore
import SwiftUI

struct ApplicationsView: View {
    @Environment(AppModel.self) private var model
    @State private var sortOrder = [KeyPathComparator(\AppFootprint.totalSize, order: .reverse)]
    @State private var showsUnusedOnly = false
    @State private var searchText = ""

    var body: some View {
        let apps = model.apps
        Group {
            if apps.isLoading && !apps.hasResults {
                ProgressView("Measuring apps and their data…")
            } else if !apps.hasResults {
                ContentUnavailableView {
                    Label("No apps measured yet", systemImage: "square.grid.2x2")
                } description: {
                    Text("Scan to see how much space each app and its data use.")
                } actions: {
                    Button("Scan Now") { model.analyze() }
                }
            } else {
                table
            }
        }
        .inspector(isPresented: Binding(get: { apps.selection != nil }, set: { if !$0 { apps.selection = nil } })) {
            if let footprint = apps.footprint(withID: apps.selection) {
                AppInspector(footprint: footprint)
                    .id(footprint.id)
                    .inspectorColumnWidth(min: 250, ideal: 260, max: 420)
            }
        }
    }

    private var table: some View {
        let rows = filteredRows.sorted(using: sortOrder)
        let largest = Double(max(rows.map(\.totalSize).max() ?? 1, 1))
        return VStack(spacing: 0) {
            HStack {
                Toggle("Not used in 6 months", isOn: $showsUnusedOnly)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                Spacer()
                Text("\(rows.count) apps · \(rows.reduce(0) { $0 + $1.totalSize }.formattedBytes)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            Divider()
            Table(rows, selection: Bindable(model.apps).selection, sortOrder: $sortOrder) {
                TableColumn("Application", value: \.app.name) { footprint in
                    HStack(spacing: 8) {
                        AppIcon(path: footprint.app.path, size: 20)
                        Text(footprint.app.name).lineLimit(1).layoutPriority(1)
                        if let version = footprint.app.version {
                            Text(version).font(.caption).foregroundStyle(.tertiary).lineLimit(1)
                        }
                    }
                }
                .width(min: 150)
                TableColumn("App", value: \.bundleSize) { footprint in
                    Text(footprint.bundleSize.formattedBytes).monospacedDigit().foregroundStyle(.secondary)
                }
                .width(min: 72, ideal: 80, max: 100)
                TableColumn("Data", value: \.dataSize) { footprint in
                    Text(footprint.dataSize.formattedBytes).monospacedDigit().foregroundStyle(.secondary)
                }
                .width(min: 72, ideal: 80, max: 100)
                TableColumn("Total", value: \.totalSize) { footprint in
                    SizeCell(size: footprint.totalSize, fraction: Double(footprint.totalSize) / largest)
                }
                .width(min: 104, ideal: 112, max: 200)
                TableColumn("Last Used", value: \.lastUsedSortKey) { footprint in
                    LastUsedCell(footprint: footprint)
                }
                .width(min: 86, ideal: 92, max: 140)
            }
        }
        .searchable(text: $searchText, placement: .toolbar, prompt: "Filter apps")
    }

    private var filteredRows: [AppFootprint] {
        model.apps.footprints.filter { footprint in
            (!showsUnusedOnly || footprint.isUnused)
                && (searchText.isEmpty || footprint.app.name.localizedCaseInsensitiveContains(searchText))
        }
    }
}

private struct LastUsedCell: View {
    let footprint: AppFootprint

    var body: some View {
        if let date = footprint.lastUsed {
            HStack(spacing: 4) {
                Text(date.formatted(date: .abbreviated, time: .omitted))
                if footprint.isUnused {
                    Image(systemName: "moon.zzz").help("Not used for over 6 months")
                }
            }
            .foregroundStyle(footprint.isUnused ? Color.orange : .secondary)
        } else {
            Text("Unknown").foregroundStyle(.tertiary)
        }
    }
}

private struct AppInspector: View {
    @Environment(AppModel.self) private var model
    let footprint: AppFootprint
    @State private var excludedLocations = Set<String>()
    @State private var isConfirming = false
    @State private var reportMessage: String?

    var body: some View {
        let app = footprint.app
        let isRunning = model.apps.isRunning(app)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    AppIcon(path: app.path, size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.name).font(.title3.weight(.semibold))
                        if let identifier = app.bundleIdentifier {
                            Text(identifier).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                        }
                    }
                }

                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                    detailRow("App", footprint.bundleSize.formattedBytes)
                    detailRow("Data", footprint.dataSize.formattedBytes)
                    detailRow("Total", footprint.totalSize.formattedBytes)
                    detailRow("Last used", footprint.lastUsed?.formatted(date: .long, time: .omitted) ?? "Unknown")
                    detailRow("Location", PathUtilities.abbreviated(PathUtilities.parent(of: app.path)))
                }
                .font(.callout)

                Divider()

                Text("Data in your Library").font(.headline)
                if footprint.dataLocations.isEmpty {
                    Text("No data folders were found for this app.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 8) {
                        ForEach(footprint.dataLocations) { location in
                            locationRow(location)
                        }
                    }
                }

                Divider()

                if isRunning {
                    Label("Quit \(app.name) before uninstalling it.", systemImage: "exclamationmark.triangle")
                        .font(.callout)
                        .foregroundStyle(.orange)
                }
                Button(role: .destructive) {
                    isConfirming = true
                } label: {
                    Label("Uninstall…", systemImage: "trash").frame(maxWidth: .infinity)
                }
                .controlSize(.large)
                .disabled(isRunning)
                Button("Show in Finder") { FinderActions.reveal(app.path) }
                    .frame(maxWidth: .infinity)
            }
            .padding(16)
        }
        .confirmationDialog("Uninstall \(app.name)?", isPresented: $isConfirming, titleVisibility: .visible) {
            Button("Move to Trash", role: .destructive) { uninstall() }
        } message: {
            Text(confirmationMessage(for: app))
        }
        .alert(
            "Uninstall finished",
            isPresented: Binding(get: { reportMessage != nil }, set: { if !$0 { reportMessage = nil } })
        ) {
            Button("OK") {}
        } message: {
            Text(reportMessage ?? "")
        }
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        GridRow {
            Text(title).foregroundStyle(.secondary)
            Text(value).monospacedDigit().lineLimit(1).truncationMode(.middle)
        }
    }

    private func locationRow(_ location: AppDataLocation) -> some View {
        HStack(spacing: 8) {
            Toggle(
                isOn: Binding(
                    get: { !excludedLocations.contains(location.path) },
                    set: { included in
                        if included {
                            excludedLocations.remove(location.path)
                        } else {
                            excludedLocations.insert(location.path)
                        }
                    }
                )
            ) { EmptyView() }
            .toggleStyle(.checkbox)
            .labelsHidden()
            .help("Remove this folder when uninstalling")
            VStack(alignment: .leading, spacing: 1) {
                Text(location.label).font(.callout)
                Text(PathUtilities.lastComponent(of: location.path))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            Text(location.size.formattedBytes).monospacedDigit().font(.callout)
            Button {
                FinderActions.reveal(location.path)
            } label: {
                Image(systemName: "magnifyingglass")
            }
            .buttonStyle(.borderless)
            .help("Show in Finder")
        }
        .help(PathUtilities.abbreviated(location.path))
    }

    private var selectedLocations: [AppDataLocation] {
        footprint.dataLocations.filter { !excludedLocations.contains($0.path) }
    }

    private var uninstallSize: Int64 {
        footprint.bundleSize + selectedLocations.reduce(0) { $0 + $1.size }
    }

    private func confirmationMessage(for app: InstalledApp) -> String {
        let folders =
            switch selectedLocations.count {
            case 0: ""
            case 1: " and 1 data folder"
            case let count: " and \(count) data folders"
            }
        return "\(app.name)\(folders) (\(uninstallSize.formattedBytes) in total) will be moved to the Trash."
    }

    private func uninstall() {
        Task {
            let report = await model.apps.uninstall(footprint, including: selectedLocations)
            model.didRemove(report.removedPaths)
            if !report.failures.isEmpty { reportMessage = report.summary(movedToTrash: true) }
        }
    }
}
