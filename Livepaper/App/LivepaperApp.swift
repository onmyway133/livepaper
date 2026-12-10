import SFSafeSymbols
import SwiftUI

@main
struct LivepaperApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    /// Same key as `Settings.showMenuBarIcon`.
    @AppStorage("general.showMenuBarIcon") private var showMenuBarIcon = true

    var body: some Scene {
        Window("Livepaper", id: WindowID.gallery) {
            HomeView()
                .frame(minWidth: 960, minHeight: 640)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultLaunchBehavior(CommandLineJob.current == nil ? .automatic : .suppressed)
        .defaultSize(width: 1320, height: 860)
        .commands {
            LivepaperCommands()
        }

        SwiftUI.Settings {
            SettingsView()
        }

        MenuBarExtra(isInserted: menuBarIconBinding) {
            MenuBarView()
        } label: {
            Image(systemSymbol: .sparklesRectangleStack)
        }
        .menuBarExtraStyle(.menu)
    }

    /// MenuBarExtra writes `isInserted` back on every scene update. Writing the same value to
    /// AppStorage still publishes a change, which updates the scene again, forever, so only
    /// real changes go through.
    private var menuBarIconBinding: Binding<Bool> {
        Binding(
            get: { showMenuBarIcon },
            set: { if $0 != showMenuBarIcon { showMenuBarIcon = $0 } }
        )
    }
}

enum WindowID {
    static let gallery = "gallery"
}
