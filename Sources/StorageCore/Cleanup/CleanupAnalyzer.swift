import Foundation

public struct CleanupAnalyzer: Sendable {
    public var rules: [CleanupRule]
    public var minimumItemSize: Int64 = 16 * 1024

    public init(rules: [CleanupRule] = CleanupCatalog.standardRules) {
        self.rules = rules
    }

    public func analyze(context: CleanupContext) async -> [CleanupGroup] {
        let found = await Parallel.map(rules) { rule in rule.findCandidates(context) }
        let candidates = Self.removingOverlaps(found)

        let flattened = candidates.enumerated().flatMap { ruleIndex, list in list.map { (ruleIndex, $0) } }
        let sizes = await DiskUsage.allocatedSizes(ofPaths: flattened.map(\.1.path))

        var itemsByRule = Array(repeating: [CleanupItem](), count: rules.count)
        for ((ruleIndex, candidate), size) in zip(flattened, sizes) where size >= minimumItemSize {
            itemsByRule[ruleIndex].append(
                CleanupItem(
                    path: candidate.path,
                    title: candidate.title,
                    detail: candidate.detail,
                    size: size,
                    modificationDate: candidate.modificationTime > 0
                        ? Date(timeIntervalSince1970: TimeInterval(candidate.modificationTime)) : nil,
                    isRecommended: candidate.isRecommended
                ))
        }
        return zip(rules, itemsByRule).compactMap { rule, items in
            items.isEmpty ? nil : CleanupGroup(rule: rule, items: items.sorted { $0.size > $1.size })
        }
    }

    static func removingOverlaps(_ lists: [[CleanupCandidate]]) -> [[CleanupCandidate]] {
        var claimed = Set<String>()
        let unique = lists.map { list in list.filter { claimed.insert($0.path).inserted } }
        return unique.map { list in
            list.filter { candidate in
                var parent = PathUtilities.parent(of: candidate.path)
                while parent != "/" {
                    if claimed.contains(parent) { return false }
                    parent = PathUtilities.parent(of: parent)
                }
                return true
            }
        }
    }
}
