import AppKit
import SwiftUI
import Observation

/// What the gallery window shows: the focused wallpaper, sheets, and import panels.
@Observable
final class AppState {
    static let shared = AppState()

    enum Tab: String, CaseIterable, Identifiable {
        case gallery
        case onThisMac
        case online

        var id: String { rawValue }

        var title: String {
            switch self {
            case .gallery: "Gallery"
            case .onThisMac: "On This Mac"
            case .online: "Online"
            }
        }
    }

    var tab: Tab = .gallery
    var searchText = ""
    /// The wallpaper the hero shows: the card last hovered, clicked, or focused with the keyboard.
    var focusedID: String?
    var customizing: Wallpaper?
    var isImporting = false
    var isAddingWebAddress = false
    var errorMessage: String?

    @ObservationIgnored private var focusTask: Task<Void, Never>?

    private init() {}

    /// Moves the hero to a wallpaper. Hovering waits a moment, so sweeping the pointer across a
    /// shelf doesn't flash every card into the backdrop.
    func focus(_ wallpaper: Wallpaper, immediately: Bool = false) {
        focusTask?.cancel()
        guard focusedID != wallpaper.id else { return }
        if immediately {
            withAnimation(.easeInOut(duration: 0.35)) { focusedID = wallpaper.id }
            return
        }
        focusTask = Task {
            try? await Task.sleep(for: .milliseconds(220))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.35)) { focusedID = wallpaper.id }
        }
    }

    /// Puts a wallpaper on the desktop, downloading it first when it's in the online catalog.
    func apply(_ wallpaper: Wallpaper, on screen: NSScreen? = nil) {
        Task {
            do {
                let local = try await WallpaperLibrary.shared.download(wallpaper)
                DesktopEngine.shared.set(local, on: screen)
            } catch is CancellationError {
                // Already downloading: the first click finishes the job.
            } catch {
                errorMessage = "\(wallpaper.title) couldn't be downloaded. Check your connection and try again."
            }
        }
    }

    /// Downloads a catalog wallpaper into the library without putting it on the desktop.
    func download(_ wallpaper: Wallpaper) {
        Task {
            do {
                _ = try await WallpaperLibrary.shared.download(wallpaper)
            } catch is CancellationError {
                // Already downloading.
            } catch {
                errorMessage = "\(wallpaper.title) couldn't be downloaded. Check your connection and try again."
            }
        }
    }

    func importItems(_ urls: [URL]) {
        var failures: [String] = []
        var last: Wallpaper?
        for url in urls {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do {
                last = try WallpaperLibrary.shared.importItem(at: url)
            } catch {
                failures.append("\(url.lastPathComponent): \(error.localizedDescription)")
            }
        }
        if let last {
            tab = .gallery
            focusedID = last.id
            Task { _ = await ThumbnailService.makeThumbnail(for: last) }
        }
        if !failures.isEmpty {
            errorMessage = failures.joined(separator: "\n")
        }
    }

    func addWebAddress(_ text: String, title: String) {
        var address = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !address.contains("://") { address = "https://" + address }
        guard let url = URL(string: address), url.host() != nil else {
            errorMessage = "That doesn't look like a web address."
            return
        }
        do {
            let name = title.isEmpty ? (url.host() ?? "Web Page") : title
            let id = try ImportService.importWebAddress(url, title: name, into: Paths.library)
            WallpaperLibrary.shared.reloadLocal()
            focusedID = id
            tab = .gallery
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func shuffle() {
        let candidates = WallpaperLibrary.shared.wallpapers.filter { $0.isLocal && !DesktopEngine.shared.activeIDs.contains($0.id) }
        guard let next = candidates.randomElement() else { return }
        DesktopEngine.shared.set(next)
    }
}
