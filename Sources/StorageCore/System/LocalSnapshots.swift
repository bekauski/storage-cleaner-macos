import Foundation

public enum LocalSnapshots {
    public static func list() async -> [String] {
        guard let output = try? await Shell.run("/usr/bin/tmutil", ["listlocalsnapshots", "/"]) else { return [] }
        return output.stdout
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.hasPrefix("com.apple.TimeMachine.") }
    }

    public static func deleteAll() async -> Bool {
        let script = "do shell script \"/usr/bin/tmutil deletelocalsnapshots /\" with administrator privileges"
        let output = try? await Shell.run("/usr/bin/osascript", ["-e", script])
        return output?.status == 0
    }
}
