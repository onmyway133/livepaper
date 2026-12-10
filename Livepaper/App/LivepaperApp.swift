import SFSafeSymbols
import SwiftUI

@main
struct LivepaperApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ObservedObject private var settings = Settings.shared

    var body: some Scene {
        Window("Livepaper", id: WindowID.gallery) {
            HomeView()
                .frame(minWidth: 960, minHeight: 640)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1320, height: 860)
        .commands {
            LivepaperCommands()
        }

        SwiftUI.Settings {
            SettingsView()
        }

        MenuBarExtra(isInserted: $settings.showMenuBarIcon) {
            MenuBarView()
        } label: {
            Image(systemSymbol: .sparklesRectangleStack)
        }
        .menuBarExtraStyle(.menu)
    }
}

enum WindowID {
    static let gallery = "gallery"
}
