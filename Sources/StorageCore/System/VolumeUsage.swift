import Foundation

public struct VolumeUsage: Sendable {
    public let name: String
    public let totalCapacity: Int64
    public let availableCapacity: Int64
    public let availableForImportantUsage: Int64
    public let dataVolumeUsed: Int64?

    public var usedCapacity: Int64 { totalCapacity - availableCapacity }
    public var purgeableCapacity: Int64 { max(0, availableForImportantUsage - availableCapacity) }

    public static func startupDisk() async -> VolumeUsage? {
        let keys: Set<URLResourceKey> = [
            .volumeLocalizedNameKey, .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
        ]
        guard let values = try? URL(fileURLWithPath: "/").resourceValues(forKeys: keys),
            let total = values.volumeTotalCapacity,
            let available = values.volumeAvailableCapacity
        else { return nil }
        let available64 = Int64(available)
        return VolumeUsage(
            name: values.volumeLocalizedName ?? "Macintosh HD",
            totalCapacity: Int64(total),
            availableCapacity: available64,
            availableForImportantUsage: max(
                available64, values.volumeAvailableCapacityForImportantUsage ?? available64),
            dataVolumeUsed: await dataVolumeCapacityInUse()
        )
    }

    private static func dataVolumeCapacityInUse() async -> Int64? {
        guard
            let output = try? await Shell.run("/usr/sbin/diskutil", ["info", "-plist", PathUtilities.dataVolumePath]),
            output.status == 0,
            let plist = try? PropertyListSerialization.propertyList(from: Data(output.stdout.utf8), format: nil),
            let info = plist as? [String: Any]
        else { return nil }
        return (info["CapacityInUse"] as? NSNumber)?.int64Value
    }
}
