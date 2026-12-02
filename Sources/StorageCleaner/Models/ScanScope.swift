import Foundation
import StorageCore

enum ScanScope: Hashable {
    case startupDisk
    case home
    case folder(URL)

    var path: String {
        switch self {
        case .startupDisk: PathUtilities.dataVolumePath
        case .home: PathUtilities.homeDirectory
        case .folder(let url): url.path
        }
    }

    var title: String {
        switch self {
        case .startupDisk: "Macintosh HD"
        case .home: "Home Folder"
        case .folder(let url): url.lastPathComponent
        }
    }
}
