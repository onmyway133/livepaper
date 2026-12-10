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
        if Settings.shared.refreshGalleryOnLaunch {
            Task { await library.refreshCatalog() }
        }
    }

    /// Livepaper keeps the wallpapers playing with no window open; the menu bar icon brings it back.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
