import StorageCore
import SwiftUI

struct OverviewView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !model.hasFullDiskAccess { FullDiskAccessBanner() }
                DiskUsageCard()

                switch model.scan.phase {
                case .scanning: ScanProgressCard()
                case .failed(let message): ScanFailedCard(message: message)
                case .idle where !model.hasAnalyzed: WelcomeCard()
                default: EmptyView()
                }

                if model.hasAnalyzed {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 16) {
                            HotspotsCard()
                                .frame(minWidth: 420, idealWidth: 420, maxWidth: .infinity)
                            VStack(spacing: 16) {
                                CleanupSummaryCard()
                                AppsSummaryCard()
                            }
                            .frame(width: 300)
                        }
                        VStack(spacing: 16) {
                            HotspotsCard()
                            CleanupSummaryCard()
                            AppsSummaryCard()
                        }
                    }
                }
            }
            .padding(20)
        }
    }
}

private struct UsageSegment: Identifiable {
    let title: String
    let bytes: Int64
    let color: Color
    let help: String
    var id: String { title }
}

private struct DiskUsageCard: View {
    @Environment(AppModel.self) private var model
    @State private var confirmingSnapshotDeletion = false

    var body: some View {
        Card(title: model.volume?.name ?? "Macintosh HD", systemImage: "internaldrive") {
            if let volume = model.volume {
                let segments = segments(for: volume)
                HStack(alignment: .firstTextBaseline) {
                    Text("\(volume.usedCapacity.formattedBytes) of \(volume.totalCapacity.formattedBytes) used")
                        .font(.title2.weight(.semibold))
                    Spacer()
                    Text("\(volume.availableCapacity.formattedBytes) free")
                        .foregroundStyle(.secondary)
                    if volume.purgeableCapacity > 100_000_000 {
                        Text("· \(volume.purgeableCapacity.formattedBytes) purgeable")
                            .foregroundStyle(.secondary)
                            .help("Space macOS frees automatically when needed, such as iCloud downloads and caches.")
                    }
                }
                .monospacedDigit()
                CapacityBar(segments: segments, total: volume.totalCapacity)
                Legend(segments: segments)
                if hasDetailedBreakdown {
                    Text(
                        "System Settings files most of this under “System Data”, “Documents” and “Applications”. Below are the actual folders. Hidden & protected data is space the scan could not read: snapshots, purgeable files and folders macOS protects."
                    )
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
                if !model.snapshots.isEmpty { snapshotRow }
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
    }

    private var snapshotRow: some View {
        HStack {
            Label(
                "Time Machine keeps \(model.snapshots.count) local snapshot\(model.snapshots.count == 1 ? "" : "s"). They count as System Data.",
                systemImage: "clock.arrow.circlepath"
            )
            .font(.callout)
            Spacer()
            Button("Delete Snapshots…") { confirmingSnapshotDeletion = true }
        }
        .confirmationDialog("Delete local Time Machine snapshots?", isPresented: $confirmingSnapshotDeletion) {
            Button("Delete Snapshots", role: .destructive) { Task { await model.deleteSnapshots() } }
        } message: {
            Text("Your Time Machine backups on other disks are not affected. macOS asks for an administrator password.")
        }
    }

    private var hasDetailedBreakdown: Bool {
        model.scan.scope == .startupDisk && model.scan.root != nil && model.volume?.dataVolumeUsed != nil
    }

    private func segments(for volume: VolumeUsage) -> [UsageSegment] {
        let free = UsageSegment(
            title: "Free", bytes: volume.availableCapacity, color: Color.secondary.opacity(0.2),
            help: "Available space.")
        guard hasDetailedBreakdown, let root = model.scan.root, let dataUsed = volume.dataVolumeUsed else {
            return [
                UsageSegment(title: "Used", bytes: volume.usedCapacity, color: .accentColor, help: "Used space."), free,
            ]
        }
        let hidden = root.children.first { $0.kind == .unaccounted }?.size ?? 0
        return [
            UsageSegment(
                title: "Your files & apps", bytes: root.size - hidden, color: .accentColor,
                help: "Everything the scan found on the data volume."),
            UsageSegment(
                title: "Hidden & protected", bytes: hidden, color: .purple,
                help: "Used space the scan could not read: local snapshots, purgeable space and protected folders."),
            UsageSegment(
                title: "macOS", bytes: max(0, volume.usedCapacity - dataUsed), color: .gray,
                help: "The sealed system volume, recovery, VM and update volumes."),
            free,
        ]
    }
}

private struct CapacityBar: View {
    let segments: [UsageSegment]
    let total: Int64

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 2) {
                ForEach(segments) { segment in
                    Rectangle()
                        .fill(segment.color.gradient)
                        .frame(width: max(0, proxy.size.width * Double(segment.bytes) / Double(max(total, 1)) - 2))
                        .help("\(segment.title): \(segment.bytes.formattedBytes). \(segment.help)")
                }
            }
        }
        .frame(height: 18)
        .clipShape(RoundedRectangle(cornerRadius: 5))
    }
}

private struct Legend: View {
    let segments: [UsageSegment]

    var body: some View {
        HStack(spacing: 16) {
            ForEach(segments) { segment in
                HStack(spacing: 5) {
                    Circle().fill(segment.color).frame(width: 8, height: 8)
                    Text(segment.title).foregroundStyle(.secondary)
                    Text(segment.bytes.formattedBytes).monospacedDigit()
                }
                .font(.caption)
                .help(segment.help)
            }
        }
    }
}

private struct WelcomeCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Card(title: "Find out what fills your disk", systemImage: "magnifyingglass") {
            Text(
                "Storage Cleaner measures every folder, including the hidden ones System Settings lumps into “System Data”, and finds caches, build leftovers and data of removed apps you can safely delete. Nothing is deleted without your confirmation."
            )
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            Button {
                model.analyze()
            } label: {
                Label("Scan \(model.scope.title)", systemImage: "arrow.clockwise")
                    .padding(.horizontal, 8)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }
}

private struct ScanProgressCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Card(title: "Scanning \(model.scope.title)…", systemImage: "arrow.clockwise") {
            ProgressView().progressViewStyle(.linear)
            if let progress = model.scan.progress {
                HStack {
                    Text("\(progress.files.formatted()) files · \(progress.bytes.formattedBytes)")
                        .monospacedDigit()
                    Spacer()
                    Button("Stop") { model.stop() }
                }
                Text(PathUtilities.abbreviated(progress.currentPath))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }
}

private struct ScanFailedCard: View {
    let message: String

    var body: some View {
        Card(title: "The scan could not start", systemImage: "exclamationmark.triangle") {
            Text(message).foregroundStyle(.secondary)
        }
    }
}

private struct HotspotsCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Card(title: "Biggest space users", systemImage: "flame") {
            let hotspots = model.scan.hotspots
            if model.scan.root == nil || model.scan.isScanning {
                Text("Results appear when the scan finishes.")
                    .foregroundStyle(.secondary)
            } else if hotspots.isEmpty {
                Text("Nothing large found.")
                    .foregroundStyle(.secondary)
            } else {
                let largest = hotspots.first?.size ?? 1
                VStack(spacing: 2) {
                    ForEach(hotspots) { node in
                        HotspotRow(node: node, fraction: Double(node.size) / Double(largest))
                    }
                }
            }
        }
    }
}

private struct HotspotRow: View {
    @Environment(AppModel.self) private var model
    let node: FileNode
    let fraction: Double
    @State private var isHovered = false

    var body: some View {
        Button {
            model.show(node)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: FileIcon.symbol(for: node))
                    .foregroundStyle(FileIcon.tint(for: node))
                    .frame(width: 20)
                let advice = node.kind == .unaccounted ? nil : SpaceAdvisor.advice(forPath: node.path)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(node.name).lineLimit(1)
                        if let advice { VerdictBadge(advice: advice) }
                    }
                    Text(PathUtilities.abbreviated(node.parent?.path ?? ""))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if let advice, advice.isSpecific {
                        Text(advice.text)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 12)
                ShareBar(fraction: fraction).frame(width: 60)
                Text(node.size.formattedBytes)
                    .monospacedDigit()
                    .frame(width: 72, alignment: .trailing)
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
            .background(isHovered ? Color.primary.opacity(0.05) : .clear, in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help("Show in Space Explorer")
        .contextMenu {
            Button("Show in Finder") { FinderActions.reveal(node.path) }
            Button("Copy Path") { FinderActions.copyPath(node.path) }
        }
    }
}

private struct CleanupSummaryCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let cleanup = model.cleanup
        Card(title: "Smart Cleanup", systemImage: "sparkles") {
            if cleanup.isAnalyzing || !cleanup.hasResults {
                ProgressView("Looking for reclaimable space…").controlSize(.small)
            } else {
                let recommended = cleanup.recommendedSize
                let toReview = cleanup.groups.reduce(0) { $0 + $1.totalSize } - recommended
                VStack(alignment: .leading, spacing: 2) {
                    Text(recommended.formattedBytes)
                        .font(.system(size: 28, weight: .semibold))
                        .monospacedDigit()
                    Text("can be freed safely").foregroundStyle(.secondary)
                }
                VStack(spacing: 6) {
                    ForEach(cleanup.categories) { category in
                        let size = cleanup.recommendedSize(in: category)
                        if size > 0 {
                            HStack {
                                Label(category.title, systemImage: category.systemImage)
                                Spacer()
                                Text(size.formattedBytes)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            .font(.callout)
                        }
                    }
                }
                if toReview > 0 {
                    Text(
                        "\(toReview.formattedBytes) more to review: old downloads, backups and leftovers of removed apps."
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
                Button("Review & Clean Up") { model.section = .cleanup }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }
}

private struct AppsSummaryCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let apps = model.apps
        Card(title: "Applications", systemImage: "square.grid.2x2") {
            if apps.isLoading || !apps.hasResults {
                ProgressView("Measuring apps and their data…").controlSize(.small)
            } else {
                let unused = apps.unusedApps
                let biggest = apps.footprints.max { $0.totalSize < $1.totalSize }
                if let biggest {
                    Text(
                        "\(biggest.app.name) is the largest: \(biggest.totalSize.formattedBytes) including \(biggest.dataSize.formattedBytes) of data."
                    )
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                }
                if !unused.isEmpty {
                    Text(
                        "\(unused.count) apps not used for 6 months use \(unused.reduce(0) { $0 + $1.totalSize }.formattedBytes)."
                    )
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
                Button("Review Apps") { model.section = .applications }
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }
}
