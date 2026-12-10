import Foundation

/// The online gallery: `catalog.json` and the `Wallpapers/` folder in the GitHub repo.
///
/// People add wallpapers with a pull request. A GitHub Action checks each one and rebuilds
/// `catalog.json`, so the app needs no server: it reads raw files from GitHub.
nonisolated enum CatalogService {
    static let repository = "onmyway133/livepaper"
    static let branch = "main"
    static let baseURL = URL(string: "https://raw.githubusercontent.com/\(repository)/\(branch)/")!
    static let repositoryURL = URL(string: "https://github.com/\(repository)")!
    static let submitURL = URL(string: "https://github.com/\(repository)/blob/\(branch)/CONTRIBUTING.md#submit-a-wallpaper")!

    struct Catalog: Decodable, Sendable {
        var version: Int
        var wallpapers: [Item]
    }

    struct Item: Decodable, Sendable {
        var id: String
        var title: String
        var description: String
        var author: String
        var license: String
        var source: String?
        var category: String?
        var tags: [String]
        var type: Int
        var fileName: String
        var arguments: String?
        var thumbnail: String?
        var version: Int
        var files: [String]
    }

    enum CatalogError: Error {
        case badResponse
        case badWallpaper
    }

    static func folderURL(for id: String) -> URL {
        baseURL.appending(path: "Wallpapers/\(id)/")
    }

    static func fetch() async throws -> Catalog {
        var request = URLRequest(url: baseURL.appending(path: "catalog.json"))
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw CatalogError.badResponse }
        return try JSONDecoder().decode(Catalog.self, from: data)
    }

    /// Downloads every file of a wallpaper, then swaps the finished folder into place, so a
    /// failed download never leaves half a wallpaper behind.
    static func download(id: String, files: [String], to library: URL) async throws {
        guard isSafe(id), files.allSatisfy(isSafe), files.contains("LivelyInfo.json") else {
            throw CatalogError.badWallpaper
        }
        let fileManager = FileManager.default
        let staging = fileManager.temporaryDirectory.appending(path: "livepaper-\(UUID().uuidString)", directoryHint: .isDirectory)
        try fileManager.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: staging) }

        try await withThrowingTaskGroup(of: Void.self) { group in
            for file in files {
                group.addTask {
                    let source = folderURL(for: id).appending(path: file)
                    let (temporary, response) = try await URLSession.shared.download(from: source)
                    guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw CatalogError.badResponse }
                    let destination = staging.appending(path: file)
                    try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try FileManager.default.moveItem(at: temporary, to: destination)
                }
            }
            try await group.waitForAll()
        }

        let target = library.appending(path: id, directoryHint: .isDirectory)
        if fileManager.fileExists(atPath: target.path) {
            _ = try fileManager.replaceItemAt(target, withItemAt: staging)
        } else {
            try fileManager.moveItem(at: staging, to: target)
        }
    }

    /// A relative path with no way out of the wallpaper folder.
    static func isSafe(_ path: String) -> Bool {
        !path.isEmpty && !path.hasPrefix("/") && !path.split(separator: "/").contains("..") && !path.contains("\\")
    }
}
