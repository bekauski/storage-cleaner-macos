import Darwin

public enum EntryKind: Sendable {
    case directory
    case file
    case symlink
    case other
}

public struct DirectoryEntry {
    public let kind: EntryKind
    public let allocatedSize: Int64
    public let logicalSize: Int64
    public let linkCount: UInt32
    public let fileID: UInt64
    public let modificationTime: Int
    public let isMountPoint: Bool

    fileprivate let nameBytes: UnsafeRawBufferPointer

    public var name: String { String(decoding: nameBytes, as: UTF8.self) }
    public var isHidden: Bool { nameBytes.first == UInt8(ascii: ".") }
}

public struct DirectoryReadError: Error, CustomStringConvertible {
    public let path: String
    public let code: Int32

    public var isPermissionDenied: Bool { code == EACCES || code == EPERM }
    public var description: String { "\(path): \(String(cString: strerror(code)))" }
}

public enum DirectoryReader {
    public static let recommendedBufferSize = 256 * 1024

    public static func forEachEntry(
        atPath path: String,
        buffer: UnsafeMutableRawBufferPointer,
        _ body: (borrowing DirectoryEntry) -> Void
    ) throws(DirectoryReadError) {
        let fd = open(path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw DirectoryReadError(path: path, code: errno) }
        defer { close(fd) }

        var request = attributeRequest
        while true {
            let count = getattrlistbulk(fd, &request, buffer.baseAddress, buffer.count, 0)
            if count == 0 { return }
            if count < 0 {
                if errno == EINTR { continue }
                throw DirectoryReadError(path: path, code: errno)
            }
            var cursor = UnsafeRawPointer(buffer.baseAddress!)
            for _ in 0..<count {
                let length = Int(cursor.loadUnaligned(as: UInt32.self))
                if let entry = decodeEntry(at: cursor) { body(entry) }
                cursor += length
            }
        }
    }

    public static func forEachEntry(
        atPath path: String,
        _ body: (borrowing DirectoryEntry) -> Void
    ) throws(DirectoryReadError) {
        let buffer = UnsafeMutableRawBufferPointer.allocate(byteCount: 64 * 1024, alignment: 16)
        defer { buffer.deallocate() }
        try forEachEntry(atPath: path, buffer: buffer, body)
    }

    private enum Attr {
        static let returnedAttrs = attrgroup_t(truncatingIfNeeded: ATTR_CMN_RETURNED_ATTRS)
        static let name = attrgroup_t(truncatingIfNeeded: ATTR_CMN_NAME)
        static let objType = attrgroup_t(truncatingIfNeeded: ATTR_CMN_OBJTYPE)
        static let modTime = attrgroup_t(truncatingIfNeeded: ATTR_CMN_MODTIME)
        static let fileID = attrgroup_t(truncatingIfNeeded: ATTR_CMN_FILEID)
        static let error = attrgroup_t(truncatingIfNeeded: ATTR_CMN_ERROR)
        static let mountStatus = attrgroup_t(truncatingIfNeeded: ATTR_DIR_MOUNTSTATUS)
        static let linkCount = attrgroup_t(truncatingIfNeeded: ATTR_FILE_LINKCOUNT)
        static let totalSize = attrgroup_t(truncatingIfNeeded: ATTR_FILE_TOTALSIZE)
        static let allocSize = attrgroup_t(truncatingIfNeeded: ATTR_FILE_ALLOCSIZE)
        static let mountedOrTrigger = UInt32(truncatingIfNeeded: DIR_MNTSTATUS_MNTPOINT | DIR_MNTSTATUS_TRIGGER)
    }

    private static let attributeRequest: attrlist = {
        var list = attrlist()
        list.bitmapcount = u_short(ATTR_BIT_MAP_COUNT)
        list.commonattr = Attr.returnedAttrs | Attr.name | Attr.error | Attr.objType | Attr.modTime | Attr.fileID
        list.dirattr = Attr.mountStatus
        list.fileattr = Attr.linkCount | Attr.totalSize | Attr.allocSize
        return list
    }()

    private static func decodeEntry(at start: UnsafeRawPointer) -> DirectoryEntry? {
        var p = start + MemoryLayout<UInt32>.size
        let returned = p.loadUnaligned(as: attribute_set_t.self)
        p += MemoryLayout<attribute_set_t>.size

        if returned.commonattr & Attr.error != 0 {
            let error = p.loadUnaligned(as: UInt32.self)
            p += MemoryLayout<UInt32>.size
            if error != 0 { return nil }
        }
        guard returned.commonattr & Attr.name != 0 else { return nil }
        let nameRef = p.loadUnaligned(as: attrreference_t.self)
        let nameBytes = UnsafeRawBufferPointer(
            start: p + Int(nameRef.attr_dataoffset),
            count: max(0, Int(nameRef.attr_length) - 1)
        )
        p += MemoryLayout<attrreference_t>.size

        var objType: UInt32 = 0
        if returned.commonattr & Attr.objType != 0 {
            objType = p.loadUnaligned(as: UInt32.self)
            p += MemoryLayout<UInt32>.size
        }
        var modificationTime = 0
        if returned.commonattr & Attr.modTime != 0 {
            modificationTime = p.loadUnaligned(as: timespec.self).tv_sec
            p += MemoryLayout<timespec>.size
        }
        var fileID: UInt64 = 0
        if returned.commonattr & Attr.fileID != 0 {
            fileID = p.loadUnaligned(as: UInt64.self)
            p += MemoryLayout<UInt64>.size
        }
        var isMountPoint = false
        if returned.dirattr & Attr.mountStatus != 0 {
            isMountPoint = p.loadUnaligned(as: UInt32.self) & Attr.mountedOrTrigger != 0
            p += MemoryLayout<UInt32>.size
        }
        var linkCount: UInt32 = 1
        if returned.fileattr & Attr.linkCount != 0 {
            linkCount = p.loadUnaligned(as: UInt32.self)
            p += MemoryLayout<UInt32>.size
        }
        var logicalSize: Int64 = 0
        if returned.fileattr & Attr.totalSize != 0 {
            logicalSize = p.loadUnaligned(as: Int64.self)
            p += MemoryLayout<Int64>.size
        }
        var allocatedSize: Int64 = 0
        if returned.fileattr & Attr.allocSize != 0 {
            allocatedSize = p.loadUnaligned(as: Int64.self)
        }

        let kind: EntryKind =
            switch objType {
            case UInt32(VDIR.rawValue): .directory
            case UInt32(VREG.rawValue): .file
            case UInt32(VLNK.rawValue): .symlink
            default: .other
            }
        return DirectoryEntry(
            kind: kind,
            allocatedSize: allocatedSize,
            logicalSize: logicalSize,
            linkCount: linkCount,
            fileID: fileID,
            modificationTime: modificationTime,
            isMountPoint: isMountPoint,
            nameBytes: nameBytes
        )
    }
}
