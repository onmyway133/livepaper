import Foundation
import UniformTypeIdentifiers

/// Turns what the user drops or picks into a wallpaper folder in the library: a Lively wallpaper
/// folder or zip, a video, a GIF, a picture, a web page file, or a web address.
nonisolated enum ImportService {
    enum ImportError: LocalizedError {
        case unsupported
        case noWallpaperInZip
        case unzipFailed

        var errorDescription: String? {
            switch self {
            case .unsupported: "Livepaper can't use this file. Try a wallpaper folder or zip, a video, a GIF, a picture, or a web page."
            case .noWallpaperInZip: "The zip has no LivelyInfo.json, so it isn't a wallpaper."
            case .unzipFailed: "The zip couldn't be opened."
            }
        }
    }

    static let videoTypes: [UTType] = [.mpeg4Movie, .quickTimeMovie, .movie]
    static let pageExtensions = ["html", "htm"]

    /// Copies the item into `library` and returns the new folder's id.
    static func importItem(at url: URL, into library: URL) throws -> String {
        let fileManager = FileManager.default
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory) else {
            throw ImportError.unsupported
        }

        if isDirectory.boolValue {
            guard fileManager.fileExists(atPath: url.appending(path: "LivelyInfo.json").path) else {
                throw ImportError.unsupported
            }
            return try copyWallpaperFolder(url, into: library)
        }

        let type = UTType(filenameExtension: url.pathExtension)
        if type?.conforms(to: .zip) == true {
            return try importZip(url, into: library)
        }

        let title = url.deletingPathExtension().lastPathComponent
        let kind: LivelyInfo.Kind
        if pageExtensions.contains(url.pathExtension.lowercased()) {
            kind = .web
        } else if type == .gif {
            kind = .gif
        } else if let type, videoTypes.contains(where: { type.conforms(to: $0) }) {
            kind = .video
        } else if type?.conforms(to: .image) == true {
            kind = .picture
        } else {
            throw ImportError.unsupported
        }

        let id = newID(for: title)
        let folder = library.appending(path: id, directoryHint: .isDirectory)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        let fileName = url.lastPathComponent
        try fileManager.copyItem(at: url, to: folder.appending(path: fileName))
        try write(info(title: title, kind: kind, fileName: fileName), to: folder)
        return id
    }

    /// Adds a web page by address. It loads from the internet each time.
    static func importWebAddress(_ address: URL, title: String, into library: URL) throws -> String {
        let id = newID(for: title)
        let folder = library.appending(path: id, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try write(info(title: title, kind: .url, fileName: address.absoluteString), to: folder)
        return id
    }

    // MARK: Helpers

    private static func importZip(_ url: URL, into library: URL) throws -> String {
        let fileManager = FileManager.default
        let staging = fileManager.temporaryDirectory.appending(path: "livepaper-import-\(UUID().uuidString)", directoryHint: .isDirectory)
        try fileManager.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: staging) }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = ["-x", "-k", url.path, staging.path]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw ImportError.unzipFailed }

        // Lively zips hold the files at the top, or inside one folder.
        if fileManager.fileExists(atPath: staging.appending(path: "LivelyInfo.json").path) {
            return try copyWallpaperFolder(staging, into: library, name: url.deletingPathExtension().lastPathComponent)
        }
        let children = (try? fileManager.contentsOfDirectory(at: staging, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
        if let inner = children.first(where: { fileManager.fileExists(atPath: $0.appending(path: "LivelyInfo.json").path) }) {
            return try copyWallpaperFolder(inner, into: library)
        }
        throw ImportError.noWallpaperInZip
    }

    private static func copyWallpaperFolder(_ folder: URL, into library: URL, name: String? = nil) throws -> String {
        let data = try Data(contentsOf: folder.appending(path: "LivelyInfo.json"))
        let info = try LivelyInfo(data: data)
        guard info.kind.isSupported else { throw ImportError.unsupported }

        let id = newID(for: name ?? folder.lastPathComponent)
        let target = library.appending(path: id, directoryHint: .isDirectory)
        try FileManager.default.copyItem(at: folder, to: target)
        FileManager.default.createFile(atPath: target.appending(path: ".imported").path, contents: nil)
        return id
    }

    private static func info(title: String, kind: LivelyInfo.Kind, fileName: String) -> LivelyInfo {
        LivelyInfo(
            title: title, description: "", author: "", license: "", contact: "", kind: kind,
            fileName: fileName, arguments: "", isAbsolutePath: false, thumbnail: nil, preview: nil,
            tags: [], version: 1, category: nil, source: nil
        )
    }

    private static func write(_ info: LivelyInfo, to folder: URL) throws {
        try info.encoded().write(to: folder.appending(path: "LivelyInfo.json"), options: .atomic)
        FileManager.default.createFile(atPath: folder.appending(path: ".imported").path, contents: nil)
    }

    /// A folder name from the title, made unique with a short suffix.
    static func newID(for title: String) -> String {
        let slug = title.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
        let suffix = UUID().uuidString.prefix(6).lowercased()
        return "\(slug.isEmpty ? "wallpaper" : String(slug.prefix(40)))-\(suffix)"
    }
}
