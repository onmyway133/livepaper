import SwiftUI

/// A wallpaper's thumbnail, filling its frame. Renders one first when the wallpaper has none.
struct ThumbnailImage: View {
    let wallpaper: Wallpaper
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            Rectangle().fill(Color(white: 0.12))
            if let image = image ?? ThumbnailCache.shared.image(for: wallpaper.id) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .transition(.opacity)
            } else if let url = wallpaper.thumbnailURL, !url.isFileURL {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    }
                }
            }
        }
        .clipped()
        .task(id: wallpaper.id) {
            await load()
        }
    }

    private func load() async {
        if let cached = ThumbnailCache.shared.image(for: wallpaper.id) {
            image = cached
            return
        }
        var url = ThumbnailService.cachedURL(for: wallpaper)
        if url == nil, wallpaper.isLocal {
            url = await ThumbnailService.makeThumbnail(for: wallpaper)
        }
        guard let url, url.isFileURL else { return }
        let loaded = await Task.detached(priority: .utility) { NSImage(contentsOf: url) }.value
        if let loaded {
            ThumbnailCache.shared.set(loaded, for: wallpaper.id)
            withAnimation(.easeOut(duration: 0.25)) { image = loaded }
        }
    }
}

/// Keeps decoded thumbnails while the app runs, so shelves scroll without reloading images.
final class ThumbnailCache {
    static let shared = ThumbnailCache()
    private let cache = NSCache<NSString, NSImage>()

    func image(for id: String) -> NSImage? { cache.object(forKey: id as NSString) }
    func set(_ image: NSImage, for id: String) { cache.setObject(image, forKey: id as NSString) }

    /// Decodes the thumbnails of local wallpapers that already have one, so the first frame shows them.
    func preload(_ wallpapers: [Wallpaper]) {
        for wallpaper in wallpapers where image(for: wallpaper.id) == nil {
            if let url = ThumbnailService.cachedURL(for: wallpaper), url.isFileURL, let loaded = NSImage(contentsOf: url) {
                set(loaded, for: wallpaper.id)
            }
        }
    }
}
