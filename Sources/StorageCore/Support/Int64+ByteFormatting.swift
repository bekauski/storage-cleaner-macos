import Foundation

extension Int64 {
    public var formattedBytes: String {
        formatted(.byteCount(style: .file, spellsOutZero: false))
    }
}
