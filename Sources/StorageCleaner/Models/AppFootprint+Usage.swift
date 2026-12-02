import Foundation
import StorageCore

extension AppFootprint {
    var isUnused: Bool {
        guard let lastUsed else { return false }
        return Date.now.timeIntervalSince(lastUsed) > ApplicationsModel.unusedInterval
    }

    var lastUsedSortKey: Double { lastUsed?.timeIntervalSince1970 ?? 0 }
}
