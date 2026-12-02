import Foundation

public struct InstalledApp: Identifiable, Hashable, Sendable {
    public let path: String
    public let name: String
    public let bundleIdentifier: String?
    public let version: String?
    let aliases: [String]
    let embeddedIdentifiers: [String]
    public let isUserRemovable: Bool

    public var id: String { path }
    public var url: URL { URL(fileURLWithPath: path) }
}
