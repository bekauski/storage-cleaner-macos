import Foundation

enum BundleInfo {
    static func read(bundleAt path: String) -> [String: Any]? {
        var candidates = [PathUtilities.join(path, "Contents/Info.plist"), PathUtilities.join(path, "Info.plist")]
        let wrapper = PathUtilities.join(path, "Wrapper")
        for entry in DiskUsage.entries(atPath: wrapper) where entry.name.hasSuffix(".app") {
            candidates.append(PathUtilities.join(wrapper, entry.name + "/Info.plist"))
        }
        for candidate in candidates {
            if let data = FileManager.default.contents(atPath: candidate),
                let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
            {
                return plist
            }
        }
        return nil
    }

    private static let embeddedFolders = [
        "PlugIns", "Extensions", "Helpers", "Frameworks", "XPCServices", "Library/LoginItems",
        "Library/LaunchServices", "Library/SystemExtensions", "Library/QuickLook", "Library/Spotlight",
    ]
    private static let embeddedExtensions = [
        ".app", ".appex", ".xpc", ".systemextension", ".qlgenerator", ".mdimporter",
    ]

    static func embeddedIdentifiers(inAppAt path: String) -> [String] {
        var identifiers: [String] = []
        for folder in embeddedFolders {
            let directory = PathUtilities.join(path, "Contents/" + folder)
            for entry in DiskUsage.entries(atPath: directory)
            where entry.kind == .directory && embeddedExtensions.contains(where: entry.name.hasSuffix) {
                let plist = PathUtilities.join(directory, entry.name + "/Contents/Info.plist")
                if let data = FileManager.default.contents(atPath: plist),
                    let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
                    let identifier = info["CFBundleIdentifier"] as? String
                {
                    identifiers.append(identifier)
                }
            }
        }
        return identifiers
    }
}
