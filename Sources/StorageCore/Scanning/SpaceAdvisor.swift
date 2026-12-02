import Foundation

public enum SpaceAdvisor {
    private struct Tip {
        let fragments: [String]
        let verdict: SpaceAdvice.Verdict
        let owner: String?
        let text: String

        init(_ fragments: String..., verdict: SpaceAdvice.Verdict, owner: String? = nil, _ text: String) {
            self.fragments = fragments
            self.verdict = verdict
            self.owner = owner
            self.text = text
        }
    }

    private static let tips: [Tip] = [
        Tip(
            "/Claude/vm_bundles/", verdict: .keep, owner: "Claude",
            "The Claude app's virtual machine, used when Claude runs code. Claude needs it."),
        Tip(
            "/User/globalStorage/state.vscdb", verdict: .keep,
            "The editor's settings, history and AI chats. Keep it."),
        Tip("/Library/Keychains/", verdict: .keep, owner: "macOS", "Your passwords and certificates."),
        Tip(
            "/private/var/vm/sleepimage", verdict: .keep, owner: "macOS",
            "Hibernation image managed by macOS; about the size of your RAM."),
        Tip(
            "/private/var/vm/", verdict: .keep, owner: "macOS", "Swap memory managed by macOS; shrinks after a restart."
        ),

        Tip(
            "/Docker.raw", verdict: .useOwner, owner: "Docker Desktop",
            "Docker Desktop's virtual disk. Run docker system prune -a, or lower the disk limit in Docker Desktop › Settings › Resources."
        ),
        Tip(
            "/.colima/", verdict: .useOwner, owner: "Colima",
            "Colima's virtual disk. Run docker system prune -a, or colima delete if you don't use Colima."),
        Tip(
            "/.lima/", verdict: .useOwner, owner: "Lima",
            "A Lima virtual machine disk. Remove unused machines with limactl delete."),
        Tip(
            "/.orbstack/", verdict: .useOwner, owner: "OrbStack",
            "OrbStack data. Prune unused images and machines in OrbStack."),
        Tip(
            "/.ollama/models", verdict: .useOwner, owner: "Ollama",
            "Ollama models. List them with ollama list, remove with ollama rm <model>."),
        Tip(
            "/sdk/system-images", verdict: .useOwner, owner: "Android Studio",
            "Android emulator images. Remove unused ones in Android Studio › SDK Manager."),
        Tip(
            "/.android/avd", verdict: .useOwner, owner: "Android Studio",
            "Android emulators. Delete unused ones in Android Studio › Device Manager."),
        Tip(
            "/Library/Android/sdk/", verdict: .useOwner, owner: "Android Studio",
            "Part of the Android SDK. Remove unused components in Android Studio › SDK Manager."),
        Tip(
            "/CoreSimulator/Devices", verdict: .useOwner, owner: "Xcode",
            "iOS simulators. Remove stale ones with xcrun simctl delete unavailable."),
        Tip(
            "/Library/Developer/CoreSimulator", verdict: .useOwner, owner: "Xcode",
            "Simulator runtimes. Remove unused ones in Xcode › Settings › Components."),
        Tip(
            "/MobileSync/Backup", verdict: .useOwner, owner: "Finder",
            "iPhone or iPad backups. Manage them in Finder › your device › Manage Backups."),
        Tip(
            ".photoslibrary", verdict: .useOwner, owner: "Photos",
            "Photos library. Turn on iCloud Photos › Optimize Mac Storage to keep originals in iCloud."),
        Tip(
            "/Library/Messages/", verdict: .useOwner, owner: "Messages",
            "Messages attachments. Remove large ones in System Settings › General › Storage › Messages."),
        Tip("/Library/Mail/", verdict: .useOwner, owner: "Mail", "Your mailboxes. Delete large messages in Mail."),
        Tip(
            "/Library/Mobile Documents", verdict: .useOwner, owner: "iCloud Drive",
            "An iCloud Drive file stored on this Mac. Right-click › Remove Download keeps it in iCloud."),
        Tip(
            "/Unity/Hub/Editor", verdict: .useOwner, owner: "Unity Hub",
            "Unity editor versions. Uninstall unused ones in Unity Hub › Installs."),
        Tip("/steamapps/", verdict: .useOwner, owner: "Steam", "Steam games. Uninstall unused games in Steam."),
        Tip(
            "/Cellar/", "/Caskroom/", "/opt/homebrew/", verdict: .useOwner, owner: "Homebrew",
            "Installed by Homebrew. Remove unused packages with brew uninstall; brew cleanup removes old versions."),

        Tip(
            "/Library/Developer/Xcode/Archives", verdict: .check,
            "Archived app builds. Keep the ones whose crash reports you may still need to read."),
        Tip(
            "/User/workspaceStorage", verdict: .check,
            "Per-project editor data: local history, AI chats and indexes. Smart Cleanup removes the entries of deleted projects."
        ),
        Tip(
            "/Library/Unity/Asset Store", verdict: .check, owner: "Unity",
            "Asset Store packages you downloaded. Unity can download them again from My Assets."),
        Tip(
            "/.cache/huggingface", "/.cache/lm-studio", "/.lmstudio/models", "/.cache/torch", "/.cache/whisper",
            verdict: .check,
            "Downloaded AI models. Delete the ones you no longer use; they are large to download again."),

        Tip(
            "/Cursor/snapshots/roots/", verdict: .safe, owner: "Cursor",
            "Cursor's agent checkpoints. Quit Cursor, then remove old ones in Smart Cleanup."),
        Tip(
            "/GoogleUpdater/crx_cache", verdict: .safe, owner: "Google Updater",
            "Updates downloaded by Google's updater. Downloaded again when needed."),
        Tip(
            "/Library/Unity/cache", verdict: .safe, owner: "Unity",
            "Unity's package cache. Unity downloads packages again when a project needs them."),
        Tip(
            "/com.apple.appstoreagent/", verdict: .safe,
            "A cached App Store download. Smart Cleanup removes stale ones."),
        Tip(
            "/iPhone Software Updates/", "/iPad Software Updates/", verdict: .safe,
            "A downloaded iPhone or iPad update. Finder downloads it again if needed."),
        Tip(
            " DeviceSupport/", verdict: .safe, owner: "Xcode",
            "Debug symbols copied from a connected device. Xcode copies them again when needed."),
        Tip("/DerivedData", verdict: .safe, owner: "Xcode", "Xcode build data. Xcode rebuilds it."),
        Tip("/node_modules", verdict: .safe, "Project dependencies; npm install brings them back."),
        Tip(
            "/.npm/", "/.yarn/berry/cache", "/pnpm/store", "/.pnpm-store", "/.bun/install/cache", "/.gradle/caches",
            "/.gradle/wrapper/dists", "/.m2/repository", "/.cargo/registry", "/.pub-cache/", "/.nuget/packages",
            verdict: .safe, "A package manager's download cache. Smart Cleanup clears it."),
        Tip("/Library/Caches/", verdict: .safe, "An app cache. The app recreates it; Smart Cleanup clears it."),
        Tip("/.cache/", verdict: .safe, "A command-line tool's cache. Recreated when needed."),
        Tip("/Library/Logs/", verdict: .safe, "A log file. Only useful when troubleshooting."),
        Tip(
            "/cores/core.", verdict: .safe, "Memory dump of a crashed app. Deleting it needs an administrator password."
        ),
        Tip("/extensions/", verdict: .useOwner, "Editor extensions. Remove unused ones in the editor."),
    ]

    private static let installerExtensions: Set<String> = ["dmg", "pkg", "mpkg", "iso", "xip", "ipsw"]

    public static func advice(forPath path: String, home: String = PathUtilities.homeDirectory) -> SpaceAdvice? {
        let path = PathUtilities.canonical(path)
        let searchable = path + "/"
        if searchable.contains("/.Trash/") || searchable.contains("/.Trashes/") {
            return SpaceAdvice(
                verdict: .safe, text: "Already deleted. Empty the Trash to free the space.", owner: nil,
                isSpecific: true)
        }
        if let advice = temporaryFolderAdvice(path) { return advice }
        if let bundle = enclosingAppBundle(of: path, home: home) {
            return bundleAdvice(bundle, forPath: path)
        }
        if let tip = tips.first(where: { tip in tip.fragments.contains { searchable.contains($0) } }) {
            return SpaceAdvice(
                verdict: tip.verdict, text: tip.text, owner: tip.owner ?? supportFolderOwner(of: path), isSpecific: true
            )
        }
        return inferredAdvice(forPath: path, home: home)
    }

    public static func removalWarning(forPaths paths: [String], home: String = PathUtilities.homeDirectory) -> String? {
        let risky = paths.compactMap { path in
            advice(forPath: path, home: home).flatMap { $0.verdict >= .useOwner ? (path, $0) : nil }
        }
        guard let (path, first) = risky.first else { return nil }
        if risky.count == 1 {
            let name = PathUtilities.lastComponent(of: path)
            let owner = first.owner.map { " \($0)" } ?? " the app it belongs to"
            return "Deleting “\(name)” directly can break\(owner). \(first.text)"
        }
        let owners = Array(Set(risky.compactMap(\.1.owner))).sorted()
        let ownerList = owners.isEmpty ? "" : " (\(owners.joined(separator: ", ")))"
        return "\(risky.count) of these items belong to apps\(ownerList). Deleting them directly can break those apps."
    }

    private static func inferredAdvice(forPath path: String, home: String) -> SpaceAdvice? {
        func advice(_ verdict: SpaceAdvice.Verdict, _ text: String, owner: String? = nil) -> SpaceAdvice {
            SpaceAdvice(verdict: verdict, text: text, owner: owner, isSpecific: false)
        }

        if PathUtilities.isPath(path, inside: home), path != home {
            let relative = String(path.dropFirst(home.count + 1))
            let components = relative.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
            guard let top = components.first else { return nil }
            if top == "Library" {
                if let owner = libraryOwner(components) {
                    return advice(
                        .useOwner,
                        "Data of \(owner). Free the space from inside the app, or uninstall it in Applications.",
                        owner: owner)
                }
                return advice(
                    .useOwner, "App data in your Library. Delete it only from inside the app that created it.")
            }
            if top.hasPrefix(".") {
                let tool = String(top.dropFirst())
                return advice(
                    .useOwner, "Data of \(tool), a command-line tool or app. Remove it with that tool.", owner: tool)
            }
            let ext = (path as NSString).pathExtension.lowercased()
            if installerExtensions.contains(ext) {
                return advice(.safe, "An installer or disk image. Not needed once the app is installed.")
            }
            return advice(.check, "Your own data. Delete it if you no longer need it.")
        }

        if path.hasPrefix("/Users/") {
            return advice(.check, "A file of another user or a shared folder.")
        }
        if path.hasPrefix("/Library/Application Support/"), let owner = supportFolderOwner(of: path) {
            return advice(
                .useOwner, "Data of \(owner), shared by all users. Free the space from inside the app.", owner: owner)
        }
        for prefix in ["/System/", "/Library/", "/private/", "/usr/", "/bin/", "/sbin/"] where path.hasPrefix(prefix) {
            return advice(.keep, "Managed by macOS or by an installed app.", owner: "macOS")
        }
        return nil
    }

    private static func temporaryFolderAdvice(_ path: String) -> SpaceAdvice? {
        let root = "/private/var/folders"
        guard PathUtilities.isPath(path, inside: root) else { return nil }
        let depth = path.dropFirst(root.count).split(separator: "/").count
        return depth > 3
            ? SpaceAdvice(
                verdict: .safe,
                text: "A temporary or cache file of an app. Quit the app first; Smart Cleanup removes old ones.",
                owner: nil, isSpecific: true)
            : SpaceAdvice(
                verdict: .keep,
                text:
                    "macOS's temporary and cache folder for your account. Smart Cleanup removes old files from it; a restart clears the rest.",
                owner: "macOS", isSpecific: true)
    }

    private static func bundleAdvice(_ bundle: String, forPath path: String) -> SpaceAdvice {
        let name = (PathUtilities.lastComponent(of: bundle) as NSString).deletingPathExtension
        if let owner = supportFolderOwner(of: bundle) {
            return SpaceAdvice(
                verdict: .keep, text: "Part of \(owner). It is removed when you uninstall \(owner).",
                owner: owner, isSpecific: false)
        }
        if bundle == path {
            return SpaceAdvice(
                verdict: .useOwner, text: "An app. Uninstall it in Applications to remove its data too.",
                owner: name, isSpecific: false)
        }
        return SpaceAdvice(
            verdict: .keep, text: "Part of the \(name) app. Uninstall \(name) in Applications to remove it.",
            owner: name, isSpecific: false)
    }

    private static func enclosingAppBundle(of path: String, home: String) -> String? {
        if let range = (path + "/").range(of: ".app/Contents/") {
            return String(path[..<path.index(range.lowerBound, offsetBy: 4)])
        }
        let applicationFolders = ["/Applications", PathUtilities.join(home, "Applications")]
        guard path.hasSuffix(".app"), applicationFolders.contains(where: { PathUtilities.isPath(path, inside: $0) })
        else { return nil }
        return path
    }

    private static let appNames = ["Code": "VS Code", "Code - Insiders": "VS Code Insiders"]

    private static func supportFolderOwner(of path: String) -> String? {
        guard let range = path.range(of: "/Library/Application Support/"),
            let folder = path[range.upperBound...].split(separator: "/").first.map(String.init)
        else { return nil }
        return appNames[folder] ?? folder
    }

    private static func libraryOwner(_ components: [String]) -> String? {
        guard components.count > 2 else { return nil }
        switch components[1] {
        case "Application Support":
            return appNames[components[2]] ?? components[2]
        case "Containers", "Group Containers", "Saved Application State", "HTTPStorages", "WebKit":
            return components[2]
        default:
            return nil
        }
    }
}
