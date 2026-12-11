import SFSafeSymbols
import SwiftUI

/// A glass chip in the top bar showing what's on the desktop. Its popover pauses or stops it,
/// so the way back to a plain desktop is always one click away, whatever the gallery shows.
struct NowPlayingButton: View {
    @State private var isPresented = false
    private var engine: DesktopEngine { .shared }
    private var library: WallpaperLibrary { .shared }

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            HStack(spacing: 8) {
                if let first = playing.first {
                    ThumbnailImage(wallpaper: first.wallpaper)
                        .frame(width: 30, height: 18)
                        .clipShape(.rect(cornerRadius: 4))
                }
                Text(title)
                    .lineLimit(1)
                    .frame(maxWidth: 160, alignment: .leading)
                Image(systemSymbol: engine.isPaused ? .pauseFill : .waveform)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .symbolEffect(.variableColor.iterative, isActive: !engine.isPaused)
            }
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .help("What's on your desktop")
        .accessibilityLabel("Now on your desktop: \(title)")
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            popover
        }
    }

    private var popover: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("On Your Desktop")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.top, 4)

            ForEach(playing, id: \.wallpaper.id) { item in
                PlayingRow(wallpaper: item.wallpaper, subtitle: subtitle(for: item)) {
                    AppState.shared.tab = .gallery
                    AppState.shared.focus(item.wallpaper, immediately: true)
                    isPresented = false
                }
            }

            Divider()
                .padding(.vertical, 4)

            ActionRow(
                symbol: engine.isPausedByUser ? .playFill : .pauseFill,
                title: engine.isPausedByUser ? "Resume" : "Pause",
                subtitle: engine.isPausedByUser ? "Start the animation again" : "Freeze it where it is"
            ) {
                engine.togglePause()
            }
            ActionRow(
                symbol: .stopFill,
                title: "Stop and Restore Desktop Picture",
                subtitle: "Takes the live wallpaper off every display"
            ) {
                isPresented = false
                engine.stop()
            }
        }
        .padding(6)
        .frame(width: 320)
    }

    // MARK: What's playing

    private struct Playing {
        let wallpaper: Wallpaper
        let screens: [NSScreen]
    }

    /// One entry per wallpaper, with the displays it's on, in screen order.
    private var playing: [Playing] {
        var order: [String] = []
        var screens: [String: [NSScreen]] = [:]
        for screen in NSScreen.screens {
            guard let id = engine.wallpaperID(for: screen) else { continue }
            if screens[id] == nil { order.append(id) }
            screens[id, default: []].append(screen)
        }
        return order.compactMap { id in
            library.wallpaper(id: id).map { Playing(wallpaper: $0, screens: screens[id] ?? []) }
        }
    }

    private var title: String {
        switch playing.count {
        case 0: "Nothing playing"
        case 1: playing[0].wallpaper.title
        default: "\(playing.count) wallpapers"
        }
    }

    private func subtitle(for item: Playing) -> String {
        let place: String
        if NSScreen.screens.count <= 1 || item.screens.count == NSScreen.screens.count {
            place = NSScreen.screens.count > 1 ? "All displays" : "Your display"
        } else {
            place = item.screens.map(\.localizedName).joined(separator: ", ")
        }
        return "\(place) · \(engine.statusText)"
    }

    // MARK: Rows

    private struct PlayingRow: View {
        let wallpaper: Wallpaper
        let subtitle: String
        let action: () -> Void
        @State private var isHovered = false

        var body: some View {
            Button(action: action) {
                HStack(spacing: 10) {
                    ThumbnailImage(wallpaper: wallpaper)
                        .frame(width: 64, height: 36)
                        .clipShape(.rect(cornerRadius: 6))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(wallpaper.title)
                            .font(.body.weight(.semibold))
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Image(systemSymbol: .chevronRight)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(isHovered ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 8))
                .contentShape(.rect(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .help("Show in the gallery")
        }
    }

    private struct ActionRow: View {
        let symbol: SFSymbol
        let title: String
        let subtitle: String
        let action: () -> Void
        @State private var isHovered = false

        var body: some View {
            Button(action: action) {
                HStack(spacing: 10) {
                    Image(systemSymbol: symbol)
                        .frame(width: 18)
                        .foregroundStyle(isHovered ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title)
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(isHovered ? AnyShapeStyle(.white.opacity(0.8)) : AnyShapeStyle(.secondary))
                    }
                    Spacer(minLength: 8)
                }
                .foregroundStyle(isHovered ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(isHovered ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 8))
                .contentShape(.rect(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
        }
    }
}
