import LaunchAtLogin
import SFSafeSymbols
import SwiftUI

struct SettingsView: View {
    enum Pane: String, CaseIterable, Identifiable {
        case general
        case playback
        case displays
        case lockScreen
        case about

        var id: String { rawValue }

        var title: String {
            switch self {
            case .general: "General"
            case .playback: "Playback"
            case .displays: "Displays"
            case .lockScreen: "Lock Screen"
            case .about: "About"
            }
        }

        var symbol: SFSymbol {
            switch self {
            case .general: .gearshape
            case .playback: .playCircle
            case .displays: .display2
            case .lockScreen: .lock
            case .about: .infoCircle
            }
        }

        var color: Color {
            switch self {
            case .general: .gray
            case .playback: .orange
            case .displays: .blue
            case .lockScreen: .indigo
            case .about: .pink
            }
        }
    }

    @State private var pane: Pane = .general

    var body: some View {
        NavigationSplitView {
            List(Pane.allCases, selection: $pane) { pane in
                Label {
                    Text(pane.title)
                } icon: {
                    BorderedIcon(symbol: pane.symbol, color: pane.color)
                }
                .tag(pane)
            }
            .navigationSplitViewColumnWidth(190)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            detail
                .formStyle(.grouped)
                .navigationTitle(pane.title)
        }
        .frame(width: 720, height: 500)
    }

    @ViewBuilder
    private var detail: some View {
        switch pane {
        case .general: GeneralPane()
        case .playback: PlaybackPane()
        case .displays: DisplaysPane()
        case .lockScreen: LockScreenPane()
        case .about: AboutPane()
        }
    }
}

private struct GeneralPane: View {
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        Form {
            Section {
                LaunchAtLogin.Toggle {
                    Text("Open at login")
                    Text("Your live wallpaper comes back after a restart.")
                }
                Toggle(isOn: $settings.showMenuBarIcon) {
                    Text("Show in menu bar")
                    Text("Pause, shuffle, and open the gallery from the menu bar.")
                }
            }
            Section("Updates") {
                Toggle(isOn: UpdaterService.shared.automaticallyChecksForUpdates) {
                    Text("Check for updates automatically")
                    Text("New versions download from GitHub. You choose when to install them.")
                }
                LabeledContent("Latest version") {
                    Button("Check Now") {
                        UpdaterService.shared.checkForUpdates()
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                }
            }
            Section("Gallery") {
                Toggle(isOn: $settings.refreshGalleryOnLaunch) {
                    Text("Check for new wallpapers")
                    Text("Loads the list of community wallpapers from GitHub when Livepaper opens.")
                }
                LabeledContent("Wallpaper folder") {
                    Button("Show in Finder") {
                        NSWorkspace.shared.open(Paths.library)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                }
            }
        }
    }
}

private struct PlaybackPane: View {
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        Form {
            Section("Save energy") {
                Toggle(isOn: $settings.pauseWhenCovered) {
                    Text("Pause when an app fills the screen")
                    Text("Full screen and zoomed apps hide the desktop, so the wallpaper stops drawing.")
                }
                Toggle(isOn: $settings.pauseOnBattery) {
                    Text("Pause on battery")
                }
                Toggle(isOn: $settings.pauseInLowPowerMode) {
                    Text("Pause in Low Power Mode")
                }
            }
            Section("Interaction") {
                Toggle(isOn: $settings.followMouse) {
                    Text("Interactive wallpapers follow the mouse")
                    Text("Sends pointer movement to web wallpapers. Clicks still go to your desktop.")
                }
                Toggle(isOn: $settings.playVideoSound) {
                    Text("Play the sound of video wallpapers")
                }
            }
        }
        .onChange(of: settings.playVideoSound) { DesktopEngine.shared.reload() }
        .onChange(of: settings.pauseWhenCovered) { DesktopEngine.shared.monitor.check() }
        .onChange(of: settings.pauseOnBattery) { DesktopEngine.shared.monitor.check() }
        .onChange(of: settings.pauseInLowPowerMode) { DesktopEngine.shared.monitor.check() }
    }
}

private struct DisplaysPane: View {
    private var engine: DesktopEngine { .shared }
    private var library: WallpaperLibrary { .shared }

    var body: some View {
        Form {
            Section {
                ForEach(NSScreen.screens, id: \.stableID) { screen in
                    DisplayRow(screen: screen)
                }
            } footer: {
                Text("Pick a wallpaper for each display, or use Set as Wallpaper in the gallery to put one on all of them.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private struct DisplayRow: View {
        let screen: NSScreen
        private var engine: DesktopEngine { .shared }
        private var library: WallpaperLibrary { .shared }

        var body: some View {
            HStack(spacing: 12) {
                BorderedIcon(symbol: .display, color: .blue, size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(screen.localizedName)
                        .font(.headline)
                    Text("\(Int(screen.frame.width)) × \(Int(screen.frame.height))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                OptionPopoverButton(options: options, selection: selection)
            }
            .padding(.vertical, 4)
        }

        private var options: [PopoverOption<String>] {
            [PopoverOption(value: "", title: "None", subtitle: "The macOS desktop picture", symbol: .photo)]
                + library.wallpapers.filter(\.isLocal).map {
                    PopoverOption(value: $0.id, title: $0.title, subtitle: $0.category.title, symbol: $0.category.symbol)
                }
        }

        private var selection: Binding<String> {
            Binding(
                get: { engine.wallpaperID(for: screen) ?? "" },
                set: { id in
                    if let wallpaper = library.wallpaper(id: id) {
                        engine.set(wallpaper, on: screen)
                    } else {
                        engine.stop(on: screen)
                    }
                }
            )
        }
    }
}

private struct LockScreenPane: View {
    @ObservedObject private var settings = Settings.shared

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $settings.matchLockScreen) {
                    Text("Match the lock screen")
                    Text("Saves a still frame of the live wallpaper as your desktop picture, which macOS shows on the lock screen and in Mission Control.")
                }
                LabeledContent("Still frame") {
                    Button("Update Now") {
                        DesktopEngine.shared.refreshStills()
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .disabled(!settings.matchLockScreen || !DesktopEngine.shared.isRunning)
                }
            } footer: {
                Text("macOS doesn't let apps animate the lock screen, so it shows a still frame. Stopping Livepaper puts your previous desktop picture back.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .onChange(of: settings.matchLockScreen) { _, isOn in
            if isOn {
                DesktopEngine.shared.refreshStills()
            } else {
                NSScreen.screens.forEach(LockScreenService.restoreOriginal(for:))
            }
        }
    }
}

private struct AboutPane: View {
    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 56, height: 56)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Livepaper")
                            .font(.title3.weight(.semibold))
                        Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
                Text("Free and open source under the GNU AGPL 3.0. Wallpapers in the gallery belong to their authors and carry their own licenses.")
                    .foregroundStyle(.secondary)
            }
            Section {
                LinkRow(symbol: .chevronLeftForwardslashChevronRight, color: .gray, title: "Source code", url: CatalogService.repositoryURL)
                LinkRow(symbol: .paintbrushPointed, color: .orange, title: "Submit a wallpaper", url: CatalogService.submitURL)
                LinkRow(symbol: .ladybug, color: .red, title: "Report a problem", url: CatalogService.repositoryURL.appending(path: "issues"))
            }
        }
    }

    private struct LinkRow: View {
        let symbol: SFSymbol
        let color: Color
        let title: String
        let url: URL

        var body: some View {
            Link(destination: url) {
                HStack(spacing: 10) {
                    BorderedIcon(symbol: symbol, color: color, size: 22)
                    Text(title)
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemSymbol: .arrowUpRight)
                        .foregroundStyle(.tertiary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }
}
