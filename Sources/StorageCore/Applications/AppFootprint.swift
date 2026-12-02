import Foundation

public struct AppDataLocation: Identifiable, Hashable, Sendable {
    public let path: String
    public let label: String
    public let size: Int64
    public var id: String { path }
}

public struct AppFootprint: Identifiable, Sendable {
    public let app: InstalledApp
    public let bundleSize: Int64
    public let dataLocations: [AppDataLocation]
    public let lastUsed: Date?

    public var id: String { app.id }
    public var dataSize: Int64 { dataLocations.reduce(0) { $0 + $1.size } }
    public var totalSize: Int64 { bundleSize + dataSize }

    public func removingLocations(where isRemoved: (String) -> Bool) -> AppFootprint {
        AppFootprint(
            app: app, bundleSize: bundleSize,
            dataLocations: dataLocations.filter { !isRemoved($0.path) }, lastUsed: lastUsed)
    }
}
