import Foundation

public enum CleanupCategory: String, CaseIterable, Identifiable, Sendable {
    case caches
    case developer
    case downloads
    case trash
    case leftovers
    case backups

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .caches: "Caches & Temporary Files"
        case .developer: "Developer"
        case .downloads: "Downloads"
        case .trash: "Trash"
        case .leftovers: "Leftovers of Removed Apps"
        case .backups: "Device Backups & Updates"
        }
    }

    public var systemImage: String {
        switch self {
        case .caches: "archivebox"
        case .developer: "hammer"
        case .downloads: "arrow.down.circle"
        case .trash: "trash"
        case .leftovers: "puzzlepiece.extension"
        case .backups: "iphone"
        }
    }
}

public enum CleanupSafety: Sendable {
    case safe
    case review
}

public struct CleanupRule: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let explanation: String
    public let category: CleanupCategory
    public let safety: CleanupSafety
    public let deletesPermanently: Bool
    let findCandidates: @Sendable (CleanupContext) -> [CleanupCandidate]

    init(
        id: String, title: String, explanation: String, category: CleanupCategory,
        safety: CleanupSafety, deletesPermanently: Bool = false,
        find: @escaping @Sendable (CleanupContext) -> [CleanupCandidate]
    ) {
        self.id = id
        self.title = title
        self.explanation = explanation
        self.category = category
        self.safety = safety
        self.deletesPermanently = deletesPermanently
        self.findCandidates = find
    }
}

public struct CleanupContext: Sendable {
    public let home: String
    public let installedIdentifiers: BundleIdentifierIndex
    public let now: Date

    public init(
        home: String = PathUtilities.homeDirectory, installedIdentifiers: BundleIdentifierIndex, now: Date = .now
    ) {
        self.home = home
        self.installedIdentifiers = installedIdentifiers
        self.now = now
    }

    func path(_ relative: String) -> String { PathUtilities.join(home, relative) }

    func isOlder(_ modificationTime: Int, thanDays days: Int) -> Bool {
        modificationTime > 0 && now.timeIntervalSince1970 - TimeInterval(modificationTime) > TimeInterval(days) * 86_400
    }
}

struct CleanupCandidate: Sendable {
    let path: String
    let title: String
    var detail: String?
    var modificationTime: Int
    var isRecommended: Bool

    init(
        path: String, title: String? = nil, detail: String? = nil, modificationTime: Int = 0, isRecommended: Bool = true
    ) {
        self.path = path
        self.title = title ?? PathUtilities.lastComponent(of: path)
        self.detail = detail
        self.modificationTime = modificationTime
        self.isRecommended = isRecommended
    }
}

public struct CleanupItem: Identifiable, Hashable, Sendable {
    public let path: String
    public let title: String
    public let detail: String?
    public let size: Int64
    public let modificationDate: Date?
    public let isRecommended: Bool

    public var id: String { path }
    public var url: URL { URL(fileURLWithPath: path) }
}

public struct CleanupGroup: Identifiable, Sendable {
    public let rule: CleanupRule
    public internal(set) var items: [CleanupItem]

    public var id: String { rule.id }
    public var totalSize: Int64 { items.reduce(0) { $0 + $1.size } }

    public mutating func removeItems(where shouldRemove: (CleanupItem) -> Bool) {
        items.removeAll(where: shouldRemove)
    }
}
