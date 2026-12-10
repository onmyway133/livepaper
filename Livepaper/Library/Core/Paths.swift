import Foundation

/// Where Livepaper keeps its files.
enum Paths {
    /// `~/Library/Application Support/Livepaper`
    static let appSupport: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appending(path: "Livepaper", directoryHint: .isDirectory)
    }()

    /// Downloaded and imported wallpaper folders.
    static let library = folder("Wallpapers")

    /// Values the user changed in a wallpaper's settings, one JSON file per wallpaper.
    static let properties = folder("Properties")

    /// Still frames set as the desktop picture, which the lock screen shows.
    static let stills = folder("Stills")

    /// Thumbnails rendered for wallpapers that came without one.
    static let thumbnails = folder("Thumbnails")

    /// Wallpapers shipped in the app bundle.
    static var bundled: URL? {
        Bundle.main.resourceURL?.appending(path: "Wallpapers", directoryHint: .isDirectory)
    }

    private static func folder(_ name: String) -> URL {
        let url = appSupport.appending(path: name, directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
