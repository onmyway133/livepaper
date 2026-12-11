import SwiftUI

/// The menu bar menu: what's playing, pause, shuffle, and a way back to the gallery.
struct MenuBarView: View {
    @Environment(\.openWindow) private var openWindow
    private var engine: DesktopEngine { .shared }
    private var library: WallpaperLibrary { .shared }

    var body: some View {
        Text(engine.statusText)
        if let current = currentTitle {
            Text(current)
        }
        Divider()

        if engine.isRunning {
            Button(engine.isPausedByUser ? "Resume" : "Pause") {
                engine.togglePause()
            }
            .keyboardShortcut("p")
        }
        Button("Shuffle") {
            AppState.shared.shuffle()
        }
        .keyboardShortcut("s")
        if engine.isRunning {
            Button("Stop and Restore Desktop Picture") {
                engine.stop()
            }
        }

        Divider()
        Button("Open Livepaper") {
            openWindow(id: WindowID.gallery)
            NSApp.activate()
        }
        .keyboardShortcut("o")
        SettingsLink {
            Text("Settings…")
        }
        .keyboardShortcut(",")
        Button("Check for Updates…") {
            UpdaterService.shared.checkForUpdates()
        }
        Divider()
        Button("Quit Livepaper") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    private var currentTitle: String? {
        let titles = NSScreen.screens.compactMap { engine.wallpaperID(for: $0) }
            .compactMap { library.wallpaper(id: $0)?.title }
        let unique = Array(NSOrderedSet(array: titles)) as? [String] ?? []
        return unique.isEmpty ? nil : unique.joined(separator: ", ")
    }
}

/// Menu commands for the app menu bar.
struct LivepaperCommands: Commands {
    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button("Check for Updates…") {
                UpdaterService.shared.checkForUpdates()
            }
        }
        CommandGroup(replacing: .newItem) {
            Button("Import Files…") {
                AppState.shared.isImporting = true
            }
            .keyboardShortcut("o")
            Button("Add Web Page…") {
                AppState.shared.isAddingWebAddress = true
            }
            .keyboardShortcut("l")
        }
        CommandMenu("Wallpaper") {
            Button("Pause or Resume") {
                DesktopEngine.shared.togglePause()
            }
            .keyboardShortcut("p", modifiers: [.command, .shift])
            Button("Shuffle") {
                AppState.shared.shuffle()
            }
            .keyboardShortcut("s", modifiers: [.command, .shift])
            Button("Stop and Restore Desktop Picture") {
                DesktopEngine.shared.stop()
            }
            .keyboardShortcut(".", modifiers: [.command, .shift])
            .disabled(!DesktopEngine.shared.isRunning)
            Divider()
            Button("Refresh Online Gallery") {
                Task { await WallpaperLibrary.shared.refreshCatalog() }
            }
            .keyboardShortcut("r")
        }
    }
}
