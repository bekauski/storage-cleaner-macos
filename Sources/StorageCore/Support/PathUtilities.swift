import Foundation

public enum PathUtilities {
    public static let dataVolumePath = "/System/Volumes/Data"

    public static var homeDirectory: String { NSHomeDirectory() }

    @inline(__always)
    public static func join(_ directory: String, _ name: String) -> String {
        directory.hasSuffix("/") ? directory + name : directory + "/" + name
    }

    public static func canonical(_ path: String) -> String {
        if path == dataVolumePath { return "/" }
        if path.hasPrefix(dataVolumePath + "/") { return String(path.dropFirst(dataVolumePath.count)) }
        return path
    }

    public static func abbreviated(_ path: String) -> String {
        let path = canonical(path)
        let home = homeDirectory
        if path == home { return "~" }
        if path.hasPrefix(home + "/") { return "~" + path.dropFirst(home.count) }
        return path
    }

    public static func isPath(_ path: String, inside ancestor: String) -> Bool {
        path == ancestor || path.hasPrefix(ancestor.hasSuffix("/") ? ancestor : ancestor + "/")
    }

    public static func parent(of path: String) -> String {
        guard let slash = path.lastIndex(of: "/"), slash != path.startIndex else { return "/" }
        return String(path[..<slash])
    }

    public static func lastComponent(of path: String) -> String {
        guard let slash = path.lastIndex(of: "/") else { return path }
        return String(path[path.index(after: slash)...])
    }
}
