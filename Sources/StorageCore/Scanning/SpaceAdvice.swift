public struct SpaceAdvice: Sendable, Equatable {
    public enum Verdict: Int, Sendable, CaseIterable, Comparable {
        case safe
        case check
        case useOwner
        case keep

        public static func < (lhs: Verdict, rhs: Verdict) -> Bool { lhs.rawValue < rhs.rawValue }

        public var title: String {
            switch self {
            case .safe: "Safe to delete"
            case .check: "Check first"
            case .useOwner: "Remove in app"
            case .keep: "Keep"
            }
        }
    }

    public let verdict: Verdict
    public let text: String
    public let owner: String?
    public let isSpecific: Bool
}
