import StorageCore

extension RemovalReport {
    func summary(movedToTrash: Bool) -> String {
        var lines = [
            movedToTrash
                ? "Moved \(removedPaths.count) items (\(removedBytes.formattedBytes)) to the Trash. Empty the Trash to free the space."
                : "Removed \(removedPaths.count) items and freed \(removedBytes.formattedBytes)."
        ]
        if !failures.isEmpty {
            lines.append("\(failures.count) could not be removed:")
            lines += failures.prefix(5).map { "• \(PathUtilities.lastComponent(of: $0.path)): \($0.reason)" }
            if failures.count > 5 { lines.append("…and \(failures.count - 5) more.") }
        }
        return lines.joined(separator: "\n")
    }
}
