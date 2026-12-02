import StorageCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationSplitView {
            List(selection: sectionBinding) {
                ForEach(AppSection.allCases) { section in
                    Label(section.title, systemImage: section.systemImage)
                        .badge(badge(for: section))
                        .tag(section)
                }
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 215, max: 260)
        } detail: {
            detail
                .navigationTitle(model.section.title)
                .navigationSubtitle(subtitle)
        }
        .toolbar { toolbar }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await model.refreshSystemInfo() }
        }
    }

    @ViewBuilder private var detail: some View {
        switch model.section {
        case .overview: OverviewView()
        case .explorer: ExplorerView()
        case .largeFiles: LargeFilesView()
        case .cleanup: CleanupView()
        case .applications: ApplicationsView()
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Picker("Scan Location", selection: scopeBinding) {
                    Label("Macintosh HD", systemImage: "internaldrive").tag(ScanScope.startupDisk)
                    Label("Home Folder", systemImage: "house").tag(ScanScope.home)
                    if case .folder(let url) = model.scope {
                        Label(url.lastPathComponent, systemImage: "folder").tag(model.scope)
                    }
                }
                .pickerStyle(.inline)
                Divider()
                Button("Choose Folder…") { model.chooseFolderToScan() }
            } label: {
                Label(model.scope.title, systemImage: "internaldrive")
                    .labelStyle(.titleAndIcon)
            }
            .help("Choose what to scan")
            .disabled(model.isBusy)
        }
        ToolbarItem(placement: .primaryAction) {
            if model.isBusy {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Button("Stop", systemImage: "stop.fill") { model.stop() }
                        .disabled(!model.scan.isScanning)
                }
            } else {
                Button(model.hasAnalyzed ? "Rescan" : "Scan", systemImage: "arrow.clockwise") { model.analyze() }
                    .help("Scan \(model.scope.title) (⌘R)")
            }
        }
    }

    private var subtitle: String {
        guard let result = model.scan.result, let scope = model.scan.scope else { return "" }
        let seconds = Double(result.duration.components.seconds)
        return
            "\(scope.title) · \(result.fileCount.formatted()) files · scanned in \(seconds.formatted(.number.precision(.fractionLength(0)))) s"
    }

    private func badge(for section: AppSection) -> Text? {
        switch section {
        case .cleanup where model.cleanup.recommendedSize > 0:
            Text(model.cleanup.recommendedSize.formattedBytes)
        case .largeFiles where !model.scan.largeFiles.isEmpty:
            Text(model.scan.largeFiles.filter { $0.size >= 100_000_000 }.count.formatted())
        case .applications where !model.apps.unusedApps.isEmpty:
            Text("\(model.apps.unusedApps.count) unused")
        default:
            nil
        }
    }

    private var sectionBinding: Binding<AppSection?> {
        Binding(get: { model.section }, set: { if let section = $0 { model.section = section } })
    }

    private var scopeBinding: Binding<ScanScope> {
        Binding(get: { model.scope }, set: { model.scope = $0 })
    }
}
