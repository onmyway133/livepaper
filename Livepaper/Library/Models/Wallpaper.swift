import Foundation
import SFSafeSymbols
import SwiftUI

/// A wallpaper in the gallery: on disk (shipped with the app, downloaded or imported), or listed
/// in the online catalog and not downloaded yet.
struct Wallpaper: Identifiable, Hashable {
    enum Origin: Hashable {
        /// Shipped inside the app bundle.
        case bundled
        /// Downloaded from the online catalog.
        case downloaded
        /// Added by the user from a folder, zip, video, or web page.
        case imported
        /// In the online catalog, not on disk yet.
        case remote(files: [String])
    }

    /// The folder name, which is also the id in the catalog.
    let id: String
    let info: LivelyInfo
    let origin: Origin
    /// The wallpaper folder on disk, or its folder URL in the catalog for a remote one.
    let folder: URL
    /// Set for a remote wallpaper: its thumbnail in the catalog.
    var remoteThumbnail: URL?

    var title: String { info.title }
    var isLocal: Bool {
        if case .remote = origin { return false }
        return true
    }

    /// The file the engine loads: a web page, video, GIF, or picture.
    var entryURL: URL {
        if info.kind == .url, let url = URL(string: info.fileName), url.scheme?.hasPrefix("http") == true {
            return url
        }
        if info.isAbsolutePath {
            return URL(fileURLWithPath: info.fileName)
        }
        return folder.appending(path: info.fileName)
    }

    var thumbnailURL: URL? {
        if let remoteThumbnail { return remoteThumbnail }
        guard let name = info.thumbnail else { return nil }
        return folder.appending(path: name)
    }

    var propertiesURL: URL {
        folder.appending(path: "LivelyProperties.json")
    }

    var category: Category {
        if origin == .imported { return .imported }
        if info.kind == .video || info.kind == .gif { return .video }
        return info.category.flatMap { Category(rawValue: $0.lowercased()) } ?? .other
    }

    var isInteractive: Bool {
        info.tags.contains { $0.caseInsensitiveCompare("interactive") == .orderedSame }
    }

    var reactsToAudio: Bool {
        info.kind == .webAudio || info.arguments.contains("--audio")
    }
}

extension Wallpaper {
    /// Gallery shelves. The order of the cases is the order of the shelves.
    enum Category: String, CaseIterable, Identifiable {
        case space
        case nature
        case abstract
        case retro
        case minimal
        case video
        case other
        case imported

        var id: String { rawValue }

        var title: String {
            switch self {
            case .space: "Space"
            case .nature: "Nature"
            case .abstract: "Abstract"
            case .retro: "Retro"
            case .minimal: "Minimal"
            case .video: "Videos"
            case .other: "More"
            case .imported: "My Wallpapers"
            }
        }

        var symbol: SFSymbol {
            switch self {
            case .space: .sparkles
            case .nature: .leaf
            case .abstract: .scribbleVariable
            case .retro: .gamecontroller
            case .minimal: .circleDotted
            case .video: .film
            case .other: .squareGrid2x2
            case .imported: .folder
            }
        }
    }
}
