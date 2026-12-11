import AppKit
import SwiftUI

/// Jobs the app runs instead of its normal start, chosen by environment variables:
///
/// - `LIVEPAPER_RENDER_THUMBNAILS=<folder>`: renders `thumbnail.jpg` for each wallpaper folder
///   in `<folder>` (the catalog's `Wallpapers/`). Existing thumbnails are kept unless
///   `LIVEPAPER_FORCE=1`. Set `LIVEPAPER_ONLY=<id>` for one wallpaper.
/// - `LIVEPAPER_SNAPSHOT_DIR=<folder>`: renders the gallery and settings to PNG files without
///   touching the desktop.
enum CommandLineJob {
    case renderThumbnails(URL)
    case snapshot(URL)

    static var current: CommandLineJob? {
        let environment = ProcessInfo.processInfo.environment
        if let path = environment["LIVEPAPER_RENDER_THUMBNAILS"] {
            return .renderThumbnails(URL(fileURLWithPath: path))
        }
        if let path = environment["LIVEPAPER_SNAPSHOT_DIR"] {
            return .snapshot(URL(fileURLWithPath: path))
        }
        return nil
    }

    static var isSnapshot: Bool {
        if case .snapshot = current { return true }
        return false
    }

    func run() async {
        switch self {
        case .renderThumbnails(let folder):
            await Self.renderThumbnails(in: folder)
        case .snapshot(let folder):
            await Self.snapshot(to: folder)
        }
    }

    // MARK: Thumbnails

    private static func renderThumbnails(in folder: URL) async {
        let environment = ProcessInfo.processInfo.environment
        let force = environment["LIVEPAPER_FORCE"] == "1"
        let only = environment["LIVEPAPER_ONLY"]

        for wallpaper in WallpaperLibrary.scan(folder, origin: .bundled) {
            if let only, wallpaper.id != only { continue }
            let target = wallpaper.folder.appending(path: wallpaper.info.thumbnail ?? "thumbnail.jpg")
            if !force, FileManager.default.fileExists(atPath: target.path) {
                print("skip \(wallpaper.id)")
                continue
            }
            guard let image = await ThumbnailService.render(wallpaper, wait: .seconds(4)) else {
                print("FAIL \(wallpaper.id)")
                continue
            }
            let scaled = ThumbnailService.scaled(image, to: CGSize(width: 960, height: 540))
            if let data = LockScreenService.jpegData(scaled, quality: 0.82) {
                try? data.write(to: target, options: .atomic)
                print("ok \(wallpaper.id) -> \(target.lastPathComponent)")
            }
        }
    }

    // MARK: Snapshots

    private static func snapshot(to folder: URL) async {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let size = CGSize(width: 1440, height: 900)
        let state = AppState.shared
        ThumbnailCache.shared.preload(WallpaperLibrary.shared.wallpapers)
        if let id = ProcessInfo.processInfo.environment["LIVEPAPER_SNAPSHOT_PLAYING"] {
            // Only the interface shows it as playing: no desktop windows, no desktop picture, nothing saved.
            DesktopEngine.shared.showAsPlayingForSnapshot(id)
        }
        if let id = ProcessInfo.processInfo.environment["LIVEPAPER_FOCUS"] {
            state.focusedID = id
        }

        render(HomeView(), size: size, to: folder.appending(path: "gallery.png"))

        state.tab = .online
        render(HomeView(), size: size, to: folder.appending(path: "gallery-online.png"))
        state.tab = .gallery

        state.searchText = "a"
        render(HomeView(), size: size, to: folder.appending(path: "gallery-search.png"))
        state.searchText = ""

        if let wallpaper = WallpaperLibrary.shared.wallpapers.first(where: { !WallpaperPropertyStore.properties(for: $0).isEmpty }) {
            render(CustomizeView(wallpaper: wallpaper).background(.background), size: CGSize(width: 560, height: 720), to: folder.appending(path: "customize.png"))
        }
        render(SettingsView(), size: CGSize(width: 720, height: 500), to: folder.appending(path: "settings.png"))
        print("snapshots in \(folder.path)")
    }

    private static func render<V: View>(_ view: V, size: CGSize, to url: URL) {
        let hosting = NSHostingView(rootView: view.environment(\.colorScheme, .dark))
        hosting.appearance = NSAppearance(named: .darkAqua)
        hosting.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: hosting.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: .now + 1.5)
        hosting.layoutSubtreeIfNeeded()
        hosting.display()
        guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { return }
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
