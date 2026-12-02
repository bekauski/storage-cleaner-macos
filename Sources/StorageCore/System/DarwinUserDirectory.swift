import Foundation

enum DarwinUserDirectory {
    static var temporary: String? { value(for: _CS_DARWIN_USER_TEMP_DIR) }
    static var cache: String? { value(for: _CS_DARWIN_USER_CACHE_DIR) }

    private static func value(for name: Int32) -> String? {
        var buffer = [CChar](repeating: 0, count: Int(PATH_MAX))
        guard confstr(name, &buffer, buffer.count) > 0 else { return nil }
        let path = String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
        return URL(fileURLWithPath: path).resolvingSymlinksInPath().path
    }
}
