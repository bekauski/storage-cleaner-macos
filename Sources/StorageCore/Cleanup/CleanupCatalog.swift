import Foundation

public enum CleanupCatalog {
    public static let standardRules: [CleanupRule] = [
        trash,
        xcodeDerivedData, xcodeDeviceSupport, simulatorCaches, xcodeArchives,
        packageManagerCaches, commandLineToolCaches, projectBuildArtifacts, editorDataForDeletedProjects,
        cursorCheckpoints,
        appWebCaches, appUpdateDownloads, applicationCaches, logs, systemTemporaryFiles,
        installers, oldDownloads,
        mailDownloads, deviceSoftwareUpdates, deviceBackups,
        appLeftovers,
    ]

    static let trash = CleanupRule(
        id: "trash", title: "Trash",
        explanation: "Files you already deleted. They keep using space until the Trash is emptied.",
        category: .trash, safety: .safe, deletesPermanently: true
    ) { context in
        Finders.children(of: context.path(".Trash"))
    }

    static let xcodeDerivedData = CleanupRule(
        id: "xcode-derived-data", title: "Xcode build data (DerivedData)",
        explanation: "Intermediate build products and indexes. Xcode rebuilds them on the next build.",
        category: .developer, safety: .safe
    ) { context in
        Finders.children(of: context.path("Library/Developer/Xcode/DerivedData")) { entry in
            CleanupCandidate(
                path: entry.path, title: Finders.projectName(fromDerivedDataFolder: entry.name),
                modificationTime: entry.modificationTime)
        }
    }

    static let xcodeDeviceSupport = CleanupRule(
        id: "xcode-device-support", title: "Device support files",
        explanation:
            "Debug symbols copied from every iPhone, iPad or Watch OS version you connected. Xcode copies them again when needed.",
        category: .developer, safety: .safe
    ) { context in
        let platforms = ["iOS", "watchOS", "tvOS", "visionOS", "xrOS", "macOS"]
        return platforms.flatMap { platform in
            Finders.children(of: context.path("Library/Developer/Xcode/\(platform) DeviceSupport")) { entry in
                CleanupCandidate(
                    path: entry.path, title: "\(platform) \(entry.name)", modificationTime: entry.modificationTime)
            }
        }
    }

    static let simulatorCaches = CleanupRule(
        id: "simulator-caches", title: "Simulator and preview caches",
        explanation: "Caches of iOS Simulator and SwiftUI previews. Recreated automatically.",
        category: .developer, safety: .safe
    ) { context in
        Finders.existing([
            (context.path("Library/Developer/CoreSimulator/Caches"), "Simulator caches"),
            (context.path("Library/Developer/Xcode/UserData/Previews"), "SwiftUI preview data"),
            (context.path("Library/Developer/XCPGDevices"), "Playground devices"),
        ])
    }

    static let xcodeArchives = CleanupRule(
        id: "xcode-archives", title: "Xcode archives",
        explanation:
            "App builds you archived for distribution. Keep the ones whose crash reports you still need to symbolicate.",
        category: .developer, safety: .review
    ) { context in
        let root = context.path("Library/Developer/Xcode/Archives")
        return DiskUsage.entries(atPath: root).filter { $0.kind == .directory }.flatMap { day in
            Finders.children(of: PathUtilities.join(root, day.name)) { entry in
                CleanupCandidate(
                    path: entry.path, title: (entry.name as NSString).deletingPathExtension,
                    detail: "Archived \(day.name)", modificationTime: entry.modificationTime,
                    isRecommended: false)
            }
        }
    }

    static let packageManagerCaches = CleanupRule(
        id: "package-caches", title: "Package manager caches",
        explanation:
            "Downloaded copies of packages kept by npm, Gradle, Cargo and others. They are downloaded again on demand.",
        category: .developer, safety: .safe
    ) { context in
        Finders.existing(
            [
                (".npm/_cacache", "npm cache"), (".npm/_npx", "npx cache"),
                (".yarn/berry/cache", "Yarn cache"), ("Library/pnpm/store", "pnpm store"),
                (".pnpm-store", "pnpm store"),
                (".bun/install/cache", "Bun cache"),
                (".gradle/caches", "Gradle caches"), (".gradle/wrapper/dists", "Gradle distributions"),
                (".m2/repository", "Maven repository"), (".ivy2/cache", "Ivy cache"),
                (".cargo/registry/cache", "Cargo downloads"), (".cargo/registry/src", "Cargo sources"),
                (".cargo/git/checkouts", "Cargo git checkouts"),
                (".pub-cache/hosted", "Dart & Flutter packages"), (".nuget/packages", "NuGet packages"),
                (".cocoapods/repos", "CocoaPods spec repos"), (".android/cache", "Android SDK cache"),
                (".composer/cache", "Composer cache"), ("Library/Unity/cache", "Unity package cache"),
            ].map { (context.path($0.0), $0.1) })
    }

    static let commandLineToolCaches = CleanupRule(
        id: "tool-caches", title: "Command-line tool caches (~/.cache)",
        explanation:
            "The standard cache folder of command-line tools. Model caches are not selected because they are large to download again.",
        category: .developer, safety: .safe
    ) { context in
        let modelCaches: Set<String> = ["huggingface", "lm-studio", "torch", "whisper", "ollama", "gpt4all"]
        return Finders.children(of: context.path(".cache")) { entry in
            CleanupCandidate(
                path: entry.path, modificationTime: entry.modificationTime,
                isRecommended: !modelCaches.contains(entry.name.lowercased()))
        }
    }

    static let projectBuildArtifacts = CleanupRule(
        id: "project-artifacts", title: "Build artifacts in your projects",
        explanation:
            "Dependencies and build output such as node_modules, Pods, target or Unity's Library folder. Projects untouched for 30 days are selected; reinstall or rebuild to get them back.",
        category: .developer, safety: .review
    ) { context in
        ProjectArtifactFinder(context: context).find()
    }

    static let editorDataForDeletedProjects = CleanupRule(
        id: "editor-orphans", title: "Editor data for deleted projects",
        explanation:
            "VS Code, Cursor and similar editors keep per-project state (history, chats, indexes). These entries belong to project folders that no longer exist.",
        category: .developer, safety: .safe
    ) { context in
        Finders.orphanedEditorWorkspaces(context: context)
    }

    static let cursorCheckpoints = CleanupRule(
        id: "cursor-checkpoints", title: "Cursor agent checkpoints",
        explanation:
            "Snapshots Cursor keeps so you can restore files to an earlier agent checkpoint. Workspaces not used for 30 days are selected. Quit Cursor before cleaning up.",
        category: .developer, safety: .review
    ) { context in
        Finders.cursorCheckpoints(context: context)
    }

    static let appWebCaches = CleanupRule(
        id: "app-web-caches", title: "Browser and Electron app caches",
        explanation:
            "Web caches of Chrome-based browsers and Electron apps (VS Code, Cursor, Slack, Discord…). Rebuilt while you use the app.",
        category: .caches, safety: .safe
    ) { context in
        Finders.chromiumCaches(in: context.path("Library/Application Support"))
    }

    static let appUpdateDownloads = CleanupRule(
        id: "update-downloads", title: "Downloaded app updates",
        explanation:
            "Update packages that app updaters keep after installing them. Downloaded again if an update is still pending.",
        category: .caches, safety: .safe
    ) { context in
        Finders.existing([
            (context.path("Library/Application Support/Google/GoogleUpdater/crx_cache"), "Google Updater downloads")
        ])
    }

    static let applicationCaches = CleanupRule(
        id: "app-caches", title: "Application caches",
        explanation:
            "Data apps store to load faster. Apps recreate it as needed; quit apps first for best results. Apple's caches are listed but not selected.",
        category: .caches, safety: .safe
    ) { context in
        Finders.children(of: context.path("Library/Caches")) { entry in
            CleanupCandidate(
                path: entry.path, modificationTime: entry.modificationTime,
                isRecommended: !entry.name.hasPrefix("com.apple."))
        }
    }

    static let logs = CleanupRule(
        id: "logs", title: "Logs and crash reports",
        explanation: "Diagnostic logs written by apps and macOS. Only useful when troubleshooting.",
        category: .caches, safety: .safe
    ) { context in
        Finders.children(of: context.path("Library/Logs"))
    }

    static let systemTemporaryFiles = CleanupRule(
        id: "system-temp", title: "Old temporary files",
        explanation:
            "Stale files in your private system folder (/private/var/folders): temporary files older than 3 days and cached App Store downloads. They count as System Data.",
        category: .caches, safety: .safe
    ) { context in
        var candidates: [CleanupCandidate] = []
        if let temporary = DarwinUserDirectory.temporary {
            candidates += Finders.children(of: temporary) { entry in
                context.isOlder(entry.modificationTime, thanDays: 3)
                    ? CleanupCandidate(
                        path: entry.path, detail: "Temporary file", modificationTime: entry.modificationTime)
                    : nil
            }
        }
        if let cache = DarwinUserDirectory.cache {
            let appStore = PathUtilities.join(cache, "com.apple.appstoreagent/com.apple.appstore")
            candidates += Finders.children(of: appStore) { entry in
                context.isOlder(entry.modificationTime, thanDays: 1)
                    ? CleanupCandidate(
                        path: entry.path, title: "App Store download", detail: "Cached download from the App Store",
                        modificationTime: entry.modificationTime)
                    : nil
            }
        }
        return candidates
    }

    private static let installerExtensions: Set<String> = ["dmg", "pkg", "mpkg", "iso", "xip", "ipsw"]

    static let installers = CleanupRule(
        id: "installers", title: "Installers and disk images",
        explanation:
            "Disk images and installer packages in Downloads. Once an app is installed they are no longer needed.",
        category: .downloads, safety: .review
    ) { context in
        let downloads = context.path("Downloads")
        let folders =
            [downloads]
            + DiskUsage.entries(atPath: downloads)
            .filter { $0.kind == .directory && !$0.isHidden && !$0.name.hasSuffix(".app") }
            .map { PathUtilities.join(downloads, $0.name) }
        return folders.flatMap { folder in
            Finders.children(of: folder) { entry in
                let ext = (entry.name as NSString).pathExtension.lowercased()
                return installerExtensions.contains(ext)
                    ? CleanupCandidate(path: entry.path, modificationTime: entry.modificationTime) : nil
            }
        }
    }

    static let oldDownloads = CleanupRule(
        id: "old-downloads", title: "Downloads older than 3 months",
        explanation: "Files in Downloads that have not changed for 90 days. Check them before deleting.",
        category: .downloads, safety: .review
    ) { context in
        Finders.children(of: context.path("Downloads")) { entry in
            let ext = (entry.name as NSString).pathExtension.lowercased()
            guard context.isOlder(entry.modificationTime, thanDays: 90), !installerExtensions.contains(ext) else {
                return nil
            }
            return CleanupCandidate(path: entry.path, modificationTime: entry.modificationTime, isRecommended: false)
        }
    }

    static let mailDownloads = CleanupRule(
        id: "mail-downloads", title: "Mail attachments opened from Mail",
        explanation: "Copies of attachments Mail saved when you opened them. The originals stay in your mailbox.",
        category: .backups, safety: .safe
    ) { context in
        Finders.children(of: context.path("Library/Containers/com.apple.mail/Data/Library/Mail Downloads"))
    }

    static let deviceSoftwareUpdates = CleanupRule(
        id: "device-updates", title: "iPhone and iPad software updates",
        explanation: "Downloaded iOS and iPadOS installers. Finder downloads them again if needed.",
        category: .backups, safety: .safe
    ) { context in
        ["iPhone", "iPad", "iPod"].flatMap { device in
            Finders.children(of: context.path("Library/iTunes/\(device) Software Updates"))
        }
    }

    static let deviceBackups = CleanupRule(
        id: "device-backups", title: "iPhone and iPad backups",
        explanation:
            "Local backups made by Finder. Delete only backups of devices you no longer use or that are also backed up to iCloud.",
        category: .backups, safety: .review
    ) { context in
        Finders.deviceBackups(in: context.path("Library/Application Support/MobileSync/Backup"))
    }

    static let appLeftovers = CleanupRule(
        id: "app-leftovers", title: "Data of apps that are no longer installed",
        explanation:
            "Containers and support folders named after apps that are not on this Mac anymore. Review them: apps on external drives also appear here.",
        category: .leftovers, safety: .review
    ) { context in
        Finders.appLeftovers(context: context)
    }
}
