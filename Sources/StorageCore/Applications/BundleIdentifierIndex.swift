public struct BundleIdentifierIndex: Sendable {
    private let identifiers: Set<String>
    private let prefixes: Set<String>

    private static let systemPrefixes = ["com.apple.", "group.com.apple.", "systemgroup.com.apple.", "apple."]

    public init(identifiers: some Sequence<String>) {
        var ids = Set<String>()
        var prefixes = Set<String>()
        for identifier in identifiers {
            let id = identifier.lowercased()
            ids.insert(id)
            let parts = id.split(separator: ".")
            if parts.count > 2 {
                for length in 2..<parts.count { prefixes.insert(parts.prefix(length).joined(separator: ".")) }
            }
        }
        self.identifiers = ids
        self.prefixes = prefixes
    }

    public func isInUse(_ identifier: String) -> Bool {
        let id = identifier.lowercased()
        if Self.systemPrefixes.contains(where: id.hasPrefix) { return true }
        if identifiers.contains(id) || prefixes.contains(id) { return true }
        let parts = id.split(separator: ".")
        if parts.count > 2 {
            for length in 2..<parts.count where identifiers.contains(parts.prefix(length).joined(separator: ".")) {
                return true
            }
            let vendorAndProduct = parts.prefix(3).joined(separator: ".")
            if prefixes.contains(vendorAndProduct) { return true }
        }
        return false
    }

    public static func looksLikeIdentifier(_ name: String) -> Bool {
        let parts = name.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count >= 2, let first = parts.first,
            (2...6).contains(first.count), first.allSatisfy({ $0.isASCII && $0.isLetter })
        else { return false }
        return parts.allSatisfy { part in
            !part.isEmpty && part.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
        }
    }
}
