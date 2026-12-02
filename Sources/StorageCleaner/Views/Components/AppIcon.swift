import AppKit
import SwiftUI

struct AppIcon: View {
    let path: String
    let size: CGFloat

    var body: some View {
        Image(nsImage: IconCache.shared.icon(forPath: path))
            .resizable()
            .frame(width: size, height: size)
    }
}

@MainActor
private final class IconCache {
    static let shared = IconCache()
    private var icons: [String: NSImage] = [:]

    func icon(forPath path: String) -> NSImage {
        if let icon = icons[path] { return icon }
        let icon = NSWorkspace.shared.icon(forFile: path)
        icons[path] = icon
        return icon
    }
}
