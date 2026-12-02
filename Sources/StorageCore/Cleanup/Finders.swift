import Foundation

struct FinderEntry {
    let path: String
    let name: String
    let kind: EntryKind
    let modificationTime: Int
}

enum Finders {
    private static let ignoredNames: Set<String> = [".DS_Store", ".localized", ".com.apple.timemachine.supported"]

    static func children(of directory: String) -> [CleanupCandidate] {
        children(of: directory) { CleanupCandidate(path: $0.path, modificationTime: $0.modificationTime) }
    }

    static func children(of directory: String, _ make: (FinderEntry) -> CleanupCandidate?) -> [CleanupCandidate] {
        DiskUsage.entries(atPath: directory).compactMap { entry in
            guard !ignoredNames.contains(entry.name), !entry.isMountPoint else { return nil }
            return make(
                FinderEntry(
                    path: PathUtilities.join(directory, entry.name), name: entry.name,
                    kind: entry.kind, modificationTime: entry.modificationTime))
        }
    }

    static func existing(_ paths: [(path: String, title: String)]) -> [CleanupCandidate] {
        paths.compactMap { path, title in
            let time = DiskUsage.modificationTime(atPath: path)
            return time > 0
                ? CleanupCandidate(
                    path: path, title: title, detail: PathUtilities.abbreviated(path), modificationTime: time) : nil
        }
    }

    static func projectName(fromDerivedDataFolder name: String) -> String {
        guard let dash = name.lastIndex(of: "-"), name.distance(from: dash, to: name.endIndex) == 29 else {
            return name
        }
        return String(name[..<dash])
    }

    private static let chromiumCacheNames: Set<String> = [
        "Cache", "Code Cache", "GPUCache", "CachedData", "CachedExtensionVSIXs", "CachedProfilesData",
        "DawnCache", "DawnGraphiteCache", "DawnWebGPUCache", "GrShaderCache", "ShaderCache",
        "component_crx_cache", "extensions_crx_cache",
    ]
    private static let serviceWorkerCacheNames: Set<String> = ["CacheStorage", "ScriptCache"]
    private static let skippedSupportFolders: Set<String> = ["MobileSync", "AddressBook", "CallHistoryDB", "Knowledge"]

    static func chromiumCaches(in supportFolder: String) -> [CleanupCandidate] {
        var found: [CleanupCandidate] = []
        var pending: [(path: String, depth: Int)] = [(supportFolder, 0)]
        while let (directory, depth) = pending.popLast() {
            let parentName = PathUtilities.lastComponent(of: directory)
            for entry in DiskUsage.entries(atPath: directory) where entry.kind == .directory && !entry.isMountPoint {
                let path = PathUtilities.join(directory, entry.name)
                let isCache =
                    chromiumCacheNames.contains(entry.name)
                    || (parentName == "Service Worker" && serviceWorkerCacheNames.contains(entry.name))
                if isCache, depth > 0 {
                    let relative = path.dropFirst(supportFolder.count + 1).replacingOccurrences(of: "/", with: " › ")
                    found.append(
                        CleanupCandidate(path: path, title: relative, modificationTime: entry.modificationTime))
                } else if depth < 4, !entry.isHidden, !entry.name.hasPrefix("com.apple."),
                    !(depth == 0 && skippedSupportFolders.contains(entry.name)),
                    !entry.name.contains(".app"), entry.name != "node_modules"
                {
                    pending.append((path, depth + 1))
                }
            }
        }
        return found
    }

    private static let editors = [
        ("Code", "VS Code"), ("Code - Insiders", "VS Code Insiders"), ("Cursor", "Cursor"),
        ("Windsurf", "Windsurf"), ("Antigravity", "Antigravity"), ("VSCodium", "VSCodium"),
        ("Kiro", "Kiro"), ("Trae", "Trae"),
    ]

    static func orphanedEditorWorkspaces(context: CleanupContext) -> [CleanupCandidate] {
        editors.flatMap { folder, editorName in
            let storage = context.path("Library/Application Support/\(folder)/User/workspaceStorage")
            return children(of: storage) { entry -> CleanupCandidate? in
                guard entry.kind == .directory,
                    let projectPath = workspaceProjectPath(PathUtilities.join(entry.path, "workspace.json")),
                    !DiskUsage.exists(atPath: projectPath)
                else { return nil }
                return CleanupCandidate(
                    path: entry.path,
                    title: "\(editorName) · \(PathUtilities.lastComponent(of: projectPath))",
                    detail: "Project no longer exists: \(PathUtilities.abbreviated(projectPath))",
                    modificationTime: entry.modificationTime
                )
            }
        }
    }

    static func workspaceProjectPath(_ workspaceFile: String) -> String? {
        guard let data = FileManager.default.contents(atPath: workspaceFile),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let location = (json["folder"] ?? json["workspace"]) as? String,
            let url = URL(string: location), url.isFileURL
        else { return nil }
        return url.path
    }

    static func cursorCheckpoints(context: CleanupContext, inactivityDays: Int = 30) -> [CleanupCandidate] {
        children(of: context.path("Library/Application Support/Cursor/snapshots/roots")) { entry in
            guard entry.kind == .directory else { return nil }
            let packTime = DiskUsage.modificationTime(atPath: PathUtilities.join(entry.path, "objects/pack"))
            let lastActivity = max(entry.modificationTime, packTime)
            let workspace = checkpointWorkspaceName(entry.name)
            return CleanupCandidate(
                path: entry.path, title: "Cursor · \(workspace)",
                detail: "Checkpoints of the “\(workspace)” workspace",
                modificationTime: lastActivity,
                isRecommended: context.isOlder(lastActivity, thanDays: inactivityDays)
            )
        }
    }

    static func checkpointWorkspaceName(_ name: String) -> String {
        guard let dash = name.lastIndex(of: "-") else { return name }
        let suffix = name[name.index(after: dash)...]
        guard suffix.count == 8, suffix.allSatisfy(\.isHexDigit) else { return name }
        return String(name[..<dash])
    }

    static func deviceBackups(in folder: String) -> [CleanupCandidate] {
        children(of: folder) { entry in
            guard entry.kind == .directory else { return nil }
            let info = PathUtilities.join(entry.path, "Info.plist")
            let plist = FileManager.default.contents(atPath: info)
                .flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: Any] }
            let device = plist?["Device Name"] as? String ?? "Unknown device"
            let product = plist?["Product Type"] as? String
            let date = (plist?["Last Backup Date"] as? Date)?.formatted(date: .abbreviated, time: .omitted)
            return CleanupCandidate(
                path: entry.path, title: device,
                detail: [product, date.map { "backed up \($0)" }].compactMap { $0 }.joined(separator: " · "),
                modificationTime: entry.modificationTime, isRecommended: false
            )
        }
    }

    private static let leftoverFolders: [(folder: String, label: String)] = [
        ("Containers", "Container"), ("Group Containers", "Group container"),
        ("Application Support", "Application Support"), ("Saved Application State", "Saved state"),
        ("HTTPStorages", "Web storage"), ("WebKit", "WebKit data"), ("Application Scripts", "Scripts"),
    ]

    static func appLeftovers(context: CleanupContext) -> [CleanupCandidate] {
        leftoverFolders.flatMap { folder, label in
            children(of: context.path("Library/" + folder)) { entry -> CleanupCandidate? in
                guard let identifier = leftoverIdentifier(entry.name, isGroupContainer: folder == "Group Containers"),
                    !context.installedIdentifiers.isInUse(identifier)
                else { return nil }
                return CleanupCandidate(
                    path: entry.path, title: identifier,
                    detail: "\(label) · no installed app uses this identifier",
                    modificationTime: entry.modificationTime, isRecommended: false
                )
            }
        }
    }

    static func leftoverIdentifier(_ name: String, isGroupContainer: Bool) -> String? {
        var identifier = name
        for suffix in [".savedState", ".binarycookies"] where identifier.hasSuffix(suffix) {
            identifier.removeLast(suffix.count)
        }
        if isGroupContainer {
            if identifier.hasPrefix("group.") {
                identifier.removeFirst(6)
            } else if let dot = identifier.firstIndex(of: "."),
                identifier.distance(from: identifier.startIndex, to: dot) == 10
            {
                identifier = String(identifier[identifier.index(after: dot)...])
            } else {
                return nil
            }
        } else if identifier.split(separator: ".").count < 3 {
            return nil
        }
        return BundleIdentifierIndex.looksLikeIdentifier(identifier) ? identifier : nil
    }
}
