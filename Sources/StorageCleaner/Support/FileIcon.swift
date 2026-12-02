import StorageCore
import SwiftUI

enum FileIcon {
    private static let groups: [(extensions: Set<String>, symbol: String)] = [
        (["mov", "mp4", "m4v", "avi", "mkv", "webm"], "film"),
        (["png", "jpg", "jpeg", "heic", "gif", "tiff", "psd", "webp", "dng"], "photo"),
        (["mp3", "m4a", "wav", "aiff", "flac", "aac"], "music.note"),
        (["zip", "gz", "tgz", "xz", "bz2", "7z", "rar", "tar", "xip"], "doc.zipper"),
        (["dmg", "iso", "pkg", "mpkg", "ipsw"], "opticaldisc"),
        (["img", "raw", "vdi", "vmdk", "qcow2", "hdd", "sparseimage", "sparsebundle"], "externaldrive"),
        (["pdf", "txt", "md", "rtf", "doc", "docx", "pages"], "doc.text"),
        (["json", "log", "db", "sqlite", "sqlite3"], "cylinder.split.1x2"),
    ]

    static func symbol(for node: FileNode) -> String {
        switch node.kind {
        case .unaccounted: return "eye.slash"
        case .directory:
            if !node.isReadable { return "lock.fill" }
            return node.name.hasSuffix(".app") ? "app.dashed" : "folder.fill"
        case .file: return symbol(forFileNamed: node.name)
        }
    }

    static func symbol(forFileNamed name: String) -> String {
        let ext = (name as NSString).pathExtension.lowercased()
        return groups.first { $0.extensions.contains(ext) }?.symbol ?? "doc"
    }

    static func tint(for node: FileNode) -> Color {
        switch node.kind {
        case .directory: node.isReadable ? .accentColor : .secondary
        case .file: .secondary
        case .unaccounted: .purple
        }
    }
}
