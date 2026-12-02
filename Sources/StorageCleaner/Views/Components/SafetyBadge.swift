import StorageCore
import SwiftUI

struct SafetyBadge: View {
    let safety: CleanupSafety

    var body: some View {
        switch safety {
        case .safe:
            CapsuleBadge(title: "Safe", color: .green).help("Recreated automatically when needed.")
        case .review:
            CapsuleBadge(title: "Review", color: .orange).help("May contain personal data. Check before deleting.")
        }
    }
}
