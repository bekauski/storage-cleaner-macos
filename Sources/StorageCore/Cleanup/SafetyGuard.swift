import Foundation

public enum SafetyGuard {
    private static let protectedSystemPaths: Set<String> = [
        "/", "/Applications", "/Library", "/System", "/Users", "/Users/Shared", "/Volumes", "/private",
        "/private/var", "/private/var/folders", "/private/tmp", "/usr", "/bin", "/sbin", "/etc", "/var",
        "/tmp", "/opt", "/cores", "/dev",
    ]
    private static let protectedHomeFolders = [
        "", "Library", "Library/Application Support", "Library/Caches", "Library/Containers",
        "Library/Group Containers", "Library/Preferences", "Library/Logs", "Library/Developer",
        "Library/Mobile Documents", "Library/CloudStorage", "Desktop", "Documents", "Downloads",
        "Pictures", "Movies", "Music", "Public", "Applications", ".Trash",
    ]
    private static let systemTreesNeverTouched = [
        "/System", "/bin", "/sbin", "/usr/bin", "/usr/lib", "/usr/libexec", "/usr/sbin", "/usr/share",
        "/private/var/db", "/private/var/vm", "/Library/Apple",
    ]
    private static let homeTreesNeverTouched = [
        "Library/Keychains", "Library/Mail", "Library/Messages", ".ssh", ".gnupg",
    ]

    public static func refusalReason(for path: String, home: String = PathUtilities.homeDirectory) -> String? {
        guard path.hasPrefix("/") else { return "Not an absolute path." }
        let components = path.split(separator: "/", omittingEmptySubsequences: false).dropFirst()
        guard !components.contains(where: { $0 == "." || $0 == ".." }) else {
            return "Path contains relative components."
        }
        let standardized = normalized(path)
        let homeProtected = protectedHomeFolders.map { $0.isEmpty ? home : PathUtilities.join(home, $0) }
        if protectedSystemPaths.contains(standardized) || homeProtected.contains(standardized) {
            return "This folder is essential to macOS or your account."
        }
        let neverTouched = systemTreesNeverTouched + homeTreesNeverTouched.map { PathUtilities.join(home, $0) }
        if neverTouched.contains(where: { PathUtilities.isPath(standardized, inside: $0) }) {
            return "Items in this location are protected."
        }
        return nil
    }

    private static func normalized(_ path: String) -> String {
        var result = PathUtilities.canonical(path)
        while result.count > 1 && result.hasSuffix("/") { result.removeLast() }
        for alias in ["/var", "/tmp", "/etc"] where result == alias || result.hasPrefix(alias + "/") {
            result = "/private" + result
        }
        return result
    }
}
