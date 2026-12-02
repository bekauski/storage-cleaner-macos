enum AppSection: String, CaseIterable, Identifiable {
    case overview, explorer, largeFiles, cleanup, applications

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: "Overview"
        case .explorer: "Space Explorer"
        case .largeFiles: "Large Files"
        case .cleanup: "Smart Cleanup"
        case .applications: "Applications"
        }
    }

    var systemImage: String {
        switch self {
        case .overview: "gauge.with.dots.needle.33percent"
        case .explorer: "folder"
        case .largeFiles: "doc.text.magnifyingglass"
        case .cleanup: "sparkles"
        case .applications: "square.grid.2x2"
        }
    }
}
