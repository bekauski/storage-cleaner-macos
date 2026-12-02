import AppKit

let outputDirectory = URL(fileURLWithPath: "Sources/StorageCleaner/Resources")
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func renderIcon(pixels: Int) -> Data {
    let size = CGFloat(pixels)
    let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
        let inset = size * 0.1
        let tile = rect.insetBy(dx: inset, dy: inset)
        let path = NSBezierPath(roundedRect: tile, xRadius: tile.width * 0.225, yRadius: tile.width * 0.225)

        NSGraphicsContext.current?.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.25)
        shadow.shadowOffset = NSSize(width: 0, height: -size * 0.01)
        shadow.shadowBlurRadius = size * 0.02
        shadow.set()
        NSColor.black.setFill()
        path.fill()
        NSGraphicsContext.current?.restoreGraphicsState()

        NSGradient(colors: [
            NSColor(calibratedRed: 0.20, green: 0.78, blue: 0.86, alpha: 1),
            NSColor(calibratedRed: 0.14, green: 0.38, blue: 0.92, alpha: 1),
        ])?.draw(in: path, angle: -60)

        let configuration = NSImage.SymbolConfiguration(pointSize: size * 0.34, weight: .semibold)
            .applying(.init(paletteColors: [.white]))
        if let drive = NSImage(systemSymbolName: "internaldrive.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration)
        {
            let driveSize = drive.size
            drive.draw(
                in: NSRect(
                    x: tile.midX - driveSize.width / 2, y: tile.midY - driveSize.height / 2 - size * 0.04,
                    width: driveSize.width, height: driveSize.height))
        }
        let sparkleConfiguration = NSImage.SymbolConfiguration(pointSize: size * 0.17, weight: .bold)
            .applying(.init(paletteColors: [NSColor(calibratedRed: 1, green: 0.93, blue: 0.55, alpha: 1)]))
        if let sparkles = NSImage(systemSymbolName: "sparkles", accessibilityDescription: nil)?
            .withSymbolConfiguration(sparkleConfiguration)
        {
            let sparkleSize = sparkles.size
            sparkles.draw(
                in: NSRect(
                    x: tile.maxX - sparkleSize.width - size * 0.09, y: tile.maxY - sparkleSize.height - size * 0.08,
                    width: sparkleSize.width, height: sparkleSize.height))
        }
        return true
    }
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    image.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
        try renderIcon(pixels: points * scale).write(to: iconset.appendingPathComponent(name))
    }
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", outputDirectory.appendingPathComponent("AppIcon.icns").path]
try iconutil.run()
iconutil.waitUntilExit()
print(iconutil.terminationStatus == 0 ? "Wrote Sources/StorageCleaner/Resources/AppIcon.icns" : "iconutil failed")
