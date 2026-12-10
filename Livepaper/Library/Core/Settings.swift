import SwiftUI

/// App preferences, one `@AppStorage` key per flag.
final class Settings: ObservableObject {
    static let shared = Settings()

    /// Pause wallpapers while an app fills the screen, so games and videos get the GPU.
    @AppStorage("playback.pauseWhenCovered") var pauseWhenCovered = true

    /// Pause wallpapers while the Mac runs on battery.
    @AppStorage("playback.pauseOnBattery") var pauseOnBattery = true

    /// Pause wallpapers while Low Power Mode is on.
    @AppStorage("playback.pauseInLowPowerMode") var pauseInLowPowerMode = true

    /// Forward mouse movement to interactive web wallpapers.
    @AppStorage("playback.followMouse") var followMouse = true

    /// Play the sound of video wallpapers. Off by default: a desktop shouldn't make noise.
    @AppStorage("playback.playVideoSound") var playVideoSound = false

    /// Save a still frame as the desktop picture, which macOS also shows on the lock screen.
    @AppStorage("lockScreen.matchStill") var matchLockScreen = true

    /// Show the menu bar icon.
    @AppStorage("general.showMenuBarIcon") var showMenuBarIcon = true

    /// Check the online gallery for new wallpapers when the app opens.
    @AppStorage("gallery.refreshOnLaunch") var refreshGalleryOnLaunch = true
}
