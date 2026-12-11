import SFSafeSymbols
import SwiftUI

/// A titled row of cards that scrolls sideways.
struct ShelfView: View {
    let title: String
    let wallpapers: [Wallpaper]
    var onSelect: (Wallpaper) -> Void

    private var state: AppState { .shared }
    private var engine: DesktopEngine { .shared }
    private var library: WallpaperLibrary { .shared }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.title2.weight(.bold))
                Text("\(wallpapers.count)")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, Layout.margin)

            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 30) {
                    ForEach(wallpapers) { wallpaper in
                        WallpaperCard(
                            wallpaper: wallpaper,
                            isActive: engine.activeIDs.contains(wallpaper.id),
                            isDownloading: library.downloading.contains(wallpaper.id),
                            onFocus: { state.focus(wallpaper) },
                            onSelect: { onSelect(wallpaper) },
                            onApply: { state.apply(wallpaper) },
                            onDownload: { state.download(wallpaper) }
                        )
                    }
                }
                .padding(.horizontal, Layout.margin)
                .padding(.top, 24)
                .padding(.bottom, 36)
            }
            .scrollClipDisabled()
            .scrollIndicators(.hidden)
        }
    }
}

/// A grid for search results.
struct ResultsGrid: View {
    let wallpapers: [Wallpaper]
    var onSelect: (Wallpaper) -> Void

    private var state: AppState { .shared }
    private var engine: DesktopEngine { .shared }
    private var library: WallpaperLibrary { .shared }

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 280, maximum: 320), spacing: 30, alignment: .top)], spacing: 36) {
            ForEach(wallpapers) { wallpaper in
                WallpaperCard(
                    wallpaper: wallpaper,
                    width: 280,
                    isActive: engine.activeIDs.contains(wallpaper.id),
                    isDownloading: library.downloading.contains(wallpaper.id),
                    onFocus: { state.focus(wallpaper) },
                    onSelect: { onSelect(wallpaper) },
                    onApply: { state.apply(wallpaper) },
                    onDownload: { state.download(wallpaper) }
                )
            }
        }
        .padding(.horizontal, Layout.margin)
        .padding(.vertical, 24)
    }
}

enum Layout {
    /// The left and right margin of the gallery, like the title-safe area of a TV.
    static let margin: CGFloat = 56
}
