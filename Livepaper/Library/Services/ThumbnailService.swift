import AppKit

/// Renders still frames of wallpapers without showing them: thumbnails for imported wallpapers,
/// and the thumbnails of the catalog (`--render-thumbnails`).
enum ThumbnailService {
    static let size = CGSize(width: 1280, height: 720)

    /// The thumbnail to show for a wallpaper: its own file, or one rendered earlier.
    static func cachedURL(for wallpaper: Wallpaper) -> URL? {
        if let url = wallpaper.thumbnailURL, !url.isFileURL || FileManager.default.fileExists(atPath: url.path) {
            return url
        }
        let cached = cacheURL(for: wallpaper)
        return FileManager.default.fileExists(atPath: cached.path) ? cached : nil
    }

    /// Renders and caches a thumbnail for a wallpaper that has none.
    static func makeThumbnail(for wallpaper: Wallpaper) async -> URL? {
        if let url = cachedURL(for: wallpaper) { return url }
        guard wallpaper.isLocal, let image = await render(wallpaper),
              let data = LockScreenService.jpegData(scaled(image, to: CGSize(width: 640, height: 360)), quality: 0.8) else {
            return nil
        }
        let url = cacheURL(for: wallpaper)
        try? data.write(to: url, options: .atomic)
        return url
    }

    /// Plays the wallpaper in a window off screen for a moment and takes a frame.
    static func render(_ wallpaper: Wallpaper, size: CGSize = size, wait: Duration = .seconds(3)) async -> NSImage? {
        let renderer = WallpaperRendererFactory.make(wallpaper, values: WallpaperPropertyStore.shared.values(for: wallpaper), muted: true)
        let window = NSWindow(
            contentRect: CGRect(origin: CGPoint(x: -size.width - 4000, y: -size.height - 4000), size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = renderer
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }

        try? await Task.sleep(for: wait)
        return await renderer.snapshot()
    }

    /// Draws the image at exactly `size` pixels, whatever the screen's scale.
    static func scaled(_ image: NSImage, to size: CGSize) -> NSImage {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return image }
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.imageInterpolation = .high
        image.draw(in: CGRect(origin: .zero, size: size), from: .zero, operation: .copy, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        let output = NSImage(size: size)
        output.addRepresentation(rep)
        return output
    }

    private static func cacheURL(for wallpaper: Wallpaper) -> URL {
        Paths.thumbnails.appending(path: "\(wallpaper.id)-\(wallpaper.info.version).jpg")
    }
}
