import StorageCore
import SwiftUI

struct VerdictBadge: View {
    let advice: SpaceAdvice

    var body: some View {
        CapsuleBadge(title: advice.verdict.title, color: advice.verdict.color)
            .help(advice.text)
    }
}

extension SpaceAdvice.Verdict {
    var color: Color {
        switch self {
        case .safe: .green
        case .check: .blue
        case .useOwner: .orange
        case .keep: .red
        }
    }
}
