import SFSafeSymbols
import SwiftUI

/// A gallery card. Like a focused poster on a TV home screen, it lifts toward the pointer,
/// tilts with it, and catches a moving highlight.
struct WallpaperCard: View {
    let wallpaper: Wallpaper
    var width: CGFloat = 300
    var isActive = false
    var isDownloading = false
    var onFocus: () -> Void = {}
    var onSelect: () -> Void = {}
    var onApply: () -> Void = {}
    var onDownload: () -> Void = {}

    @State private var isHovered = false
    @State private var tilt = CGSize.zero
    @State private var glare = UnitPoint.center
    @FocusState private var isFocused: Bool

    private var isLifted: Bool { isHovered || isFocused }
    private var height: CGFloat { width * 9 / 16 }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            artwork
            caption
        }
        .frame(width: width)
        .contentShape(.rect)
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onChange(of: isFocused) { _, focused in
            if focused { onFocus() }
        }
        .onKeyPress(.return) {
            onApply()
            return .handled
        }
        .onTapGesture(perform: onSelect)
        .contextMenu { WallpaperMenuItems(wallpaper: wallpaper) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(wallpaper.isLocal ? "Click to set as wallpaper" : "Click to download and set as wallpaper")
    }

    private var artwork: some View {
        ZStack(alignment: .topLeading) {
            ThumbnailImage(wallpaper: wallpaper)
                .frame(width: width, height: height)

            // The moving highlight: light reflecting off the card where the pointer is.
            RadialGradient(
                colors: [.white.opacity(0.32), .white.opacity(0)],
                center: glare,
                startRadius: 0,
                endRadius: width * 0.75
            )
            .blendMode(.plusLighter)
            .opacity(isHovered ? 1 : 0)

            badges
                .padding(10)

            if isDownloading {
                ZStack {
                    Rectangle().fill(.black.opacity(0.45))
                    ProgressView()
                        .controlSize(.regular)
                }
            }
        }
        .frame(width: width, height: height)
        .clipShape(.rect(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(isLifted ? 0.6 : 0.3), radius: isLifted ? 28 : 8, y: isLifted ? 22 : 5)
        .rotation3DEffect(.degrees(tilt.height), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
        .rotation3DEffect(.degrees(tilt.width), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
        .scaleEffect(isLifted ? 1.1 : 1)
        .zIndex(isLifted ? 1 : 0)
        .animation(.spring(response: 0.35, dampingFraction: 0.72), value: isLifted)
        .animation(.interactiveSpring(response: 0.25, dampingFraction: 0.8), value: tilt)
        .onContinuousHover { phase in
            switch phase {
            case .active(let location):
                if !isHovered {
                    isHovered = true
                    onFocus()
                }
                let x = location.x / width - 0.5
                let y = location.y / height - 0.5
                tilt = CGSize(width: x * 12, height: -y * 10)
                glare = UnitPoint(x: location.x / width, y: location.y / height)
            case .ended:
                isHovered = false
                tilt = .zero
            }
        }
    }

    @ViewBuilder
    private var badges: some View {
        HStack(spacing: 6) {
            if isActive {
                Badge(symbol: .checkmarkCircleFill, text: "On Desktop", isProminent: true)
            }
            if !wallpaper.isLocal && !isDownloading {
                Button(action: onDownload) {
                    Image(systemSymbol: .icloudAndArrowDown)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.small)
                .help("Download to this Mac")
                .accessibilityLabel("Download")
            }
            if wallpaper.isInteractive {
                Badge(symbol: .pointerArrowRays, text: nil)
            }
        }
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(wallpaper.title)
                .font(.headline)
                .lineLimit(1)
                .foregroundStyle(isLifted ? .primary : .secondary)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
        .offset(y: isLifted ? 12 : 0)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: isLifted)
    }

    private var subtitle: String {
        let author = wallpaper.info.author.isEmpty ? nil : wallpaper.info.author
        let kind: String = switch wallpaper.info.kind {
        case .video: "Video"
        case .gif: "GIF"
        case .picture: "Picture"
        case .url: "Web page"
        default: wallpaper.isInteractive ? "Interactive" : "Animated"
        }
        return [kind, author].compactMap { $0 }.joined(separator: " · ")
    }

    private struct Badge: View {
        let symbol: SFSymbol
        let text: String?
        var isProminent = false

        var body: some View {
            HStack(spacing: 4) {
                Image(systemSymbol: symbol)
                if let text {
                    Text(text)
                }
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, text == nil ? 6 : 9)
            .padding(.vertical, 5)
            .foregroundStyle(isProminent ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .background(isProminent ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.clear), in: .capsule)
            .glassEffect(.regular, in: .capsule)
        }
    }
}

/// The actions for a wallpaper, shared by the card's context menu and the hero's More menu.
struct WallpaperMenuItems: View {
    let wallpaper: Wallpaper

    var body: some View {
        if DesktopEngine.shared.activeIDs.contains(wallpaper.id) {
            Button("Stop This Wallpaper") { DesktopEngine.shared.stop(wallpaperID: wallpaper.id) }
        } else {
            Button("Set as Wallpaper") { AppState.shared.apply(wallpaper) }
        }
        if NSScreen.screens.count > 1 {
            Menu("Set on Display") {
                ForEach(NSScreen.screens, id: \.stableID) { screen in
                    Button(screen.localizedName) { AppState.shared.apply(wallpaper, on: screen) }
                }
            }
        }
        if !WallpaperPropertyStore.properties(for: wallpaper).isEmpty {
            Button("Customize…") { AppState.shared.customizing = wallpaper }
        }
        if wallpaper.isLocal {
            Divider()
            Button("Show in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([wallpaper.folder])
            }
        }
        if wallpaper.origin == .downloaded || wallpaper.origin == .imported {
            Button("Move to Trash", role: .destructive) {
                WallpaperLibrary.shared.remove(wallpaper)
            }
        }
    }
}
