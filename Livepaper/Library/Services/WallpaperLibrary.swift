import Foundation
import Observation

/// Every wallpaper the gallery shows: shipped in the app, downloaded, imported, and the ones in
/// the online catalog that aren't downloaded yet.
@Observable
final class WallpaperLibrary {
    static let shared = WallpaperLibrary()

    private(set) var wallpapers: [Wallpaper] = []
    private(set) var isRefreshingCatalog = false
    private(set) var catalogError: String?
    /// Ids being downloaded now.
    private(set) var downloading: Set<String> = []

    @ObservationIgnored private var local: [Wallpaper] = []
    @ObservationIgnored private var remote: [Wallpaper] = []

    private init() {}

    func wallpaper(id: String) -> Wallpaper? {
        wallpapers.first { $0.id == id }
    }

    /// Wallpapers grouped into shelves, in `Category` order, skipping empty ones.
    var shelves: [(category: Wallpaper.Category, wallpapers: [Wallpaper])] {
        Wallpaper.Category.allCases.compactMap { category in
            let items = wallpapers.filter { $0.category == category }
            return items.isEmpty ? nil : (category, items)
        }
    }

    // MARK: Local

    /// Reads the shipped and saved wallpaper folders again.
    func reloadLocal() {
        var byID: [String: Wallpaper] = [:]

        if let bundled = Paths.bundled {
            for wallpaper in Self.scan(bundled, origin: .bundled) {
                byID[wallpaper.id] = wallpaper
            }
        }
        for wallpaper in Self.scan(Paths.library, origin: .downloaded) {
            // A download of a newer version replaces the copy in the app.
            if let existing = byID[wallpaper.id], existing.info.version > wallpaper.info.version {
                continue
            }
            byID[wallpaper.id] = wallpaper
        }

        local = byID.values.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        merge()
    }

    static func scan(_ directory: URL, origin: Wallpaper.Origin) -> [Wallpaper] {
        let folders = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
        return folders.compactMap { folder in
            guard let data = try? Data(contentsOf: folder.appending(path: "LivelyInfo.json")),
                  let info = try? LivelyInfo(data: data), info.kind.isSupported else {
                return nil
            }
            var wallpaperOrigin = origin
            if origin == .downloaded, FileManager.default.fileExists(atPath: folder.appending(path: ".imported").path) {
                wallpaperOrigin = .imported
            }
            return Wallpaper(id: folder.lastPathComponent, info: info, origin: wallpaperOrigin, folder: folder)
        }
    }

    // MARK: Catalog

    /// Fetches the online catalog and lists wallpapers that aren't on this Mac yet.
    func refreshCatalog() async {
        guard !isRefreshingCatalog else { return }
        isRefreshingCatalog = true
        defer { isRefreshingCatalog = false }
        do {
            let catalog = try await CatalogService.fetch()
            remote = catalog.wallpapers.compactMap { item in
                guard let kind = LivelyInfo.Kind(rawValue: item.type), kind.isSupported else { return nil }
                let info = LivelyInfo(
                    title: item.title, description: item.description, author: item.author,
                    license: item.license, contact: "", kind: kind, fileName: item.fileName,
                    arguments: item.arguments ?? "", isAbsolutePath: false, thumbnail: item.thumbnail,
                    preview: nil, tags: item.tags, version: item.version, category: item.category, source: item.source
                )
                let folder = CatalogService.folderURL(for: item.id)
                var wallpaper = Wallpaper(id: item.id, info: info, origin: .remote(files: item.files), folder: folder)
                wallpaper.remoteThumbnail = item.thumbnail.map { folder.appending(path: $0) }
                return wallpaper
            }
            catalogError = nil
            merge()
        } catch {
            catalogError = "Couldn't load the online gallery. Wallpapers on this Mac still work."
        }
    }

    /// Downloads a catalog wallpaper into the library, then returns its local copy.
    func download(_ wallpaper: Wallpaper) async throws -> Wallpaper {
        guard case .remote(let files) = wallpaper.origin else { return wallpaper }
        // A second click while it downloads shouldn't start another copy.
        guard !downloading.contains(wallpaper.id) else { throw CancellationError() }
        downloading.insert(wallpaper.id)
        defer { downloading.remove(wallpaper.id) }

        try await CatalogService.download(id: wallpaper.id, files: files, to: Paths.library)
        reloadLocal()
        guard let local = self.wallpaper(id: wallpaper.id), local.isLocal else {
            throw CatalogService.CatalogError.badWallpaper
        }
        return local
    }

    // MARK: Import and remove

    @discardableResult
    func importItem(at url: URL) throws -> Wallpaper {
        let id = try ImportService.importItem(at: url, into: Paths.library)
        reloadLocal()
        guard let wallpaper = wallpaper(id: id) else { throw ImportService.ImportError.unsupported }
        return wallpaper
    }

    /// Deletes a downloaded or imported wallpaper. Shipped ones stay.
    func remove(_ wallpaper: Wallpaper) {
        guard wallpaper.origin == .downloaded || wallpaper.origin == .imported else { return }
        try? FileManager.default.trashItem(at: wallpaper.folder, resultingItemURL: nil)
        reloadLocal()
        DesktopEngine.shared.reload()
    }

    private func merge() {
        let localIDs = Set(local.map(\.id))
        wallpapers = local + remote.filter { !localIDs.contains($0.id) }
    }
}
