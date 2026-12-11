import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        let library = WallpaperLibrary.shared
        library.reloadLocal()

        if let job = CommandLineJob.current {
            Task {
                await job.run()
                exit(0)
            }
            return
        }

        DesktopEngine.shared.start()
        UpdaterService.shared.start()
        if Settings.shared.refreshGalleryOnLaunch {
            Task { await library.refreshCatalog() }
        }
        startDemoIfRequested()
        focusIfRequested()
    }

    /// `LIVEPAPER_FOCUS=<id>` opens the gallery with that wallpaper in the preview, for screenshots.
    private func focusIfRequested() {
        guard let id = ProcessInfo.processInfo.environment["LIVEPAPER_FOCUS"] else { return }
        Task {
            // Wait for the gallery to pick its first wallpaper, then replace it.
            try? await Task.sleep(for: .seconds(1))
            if let wallpaper = WallpaperLibrary.shared.wallpapers.first(where: { $0.id == id }) {
                AppState.shared.focus(wallpaper, immediately: true)
            }
        }
    }

    /// `LIVEPAPER_DEMO=<seconds>` steps the gallery's preview through the wallpapers on its own,
    /// for recording the README video without touching the mouse. `LIVEPAPER_DEMO_ONLY=<prefix>`
    /// limits it to wallpapers whose id starts with the prefix (for example `lofi-`).
    private func startDemoIfRequested() {
        guard let value = ProcessInfo.processInfo.environment["LIVEPAPER_DEMO"] else { return }
        let prefix = ProcessInfo.processInfo.environment["LIVEPAPER_DEMO_ONLY"] ?? ""
        let interval = max(Double(value) ?? 5, 1)
        Task {
            var index = 0
            while true {
                let wallpapers = WallpaperLibrary.shared.wallpapers.filter { $0.isLocal && $0.id.hasPrefix(prefix) }
                if !wallpapers.isEmpty {
                    AppState.shared.focus(wallpapers[index % wallpapers.count], immediately: true)
                    index += 1
                }
                try? await Task.sleep(for: .seconds(interval))
            }
        }
    }

    /// Livepaper keeps the wallpapers playing with no window open; the menu bar icon brings it back.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
